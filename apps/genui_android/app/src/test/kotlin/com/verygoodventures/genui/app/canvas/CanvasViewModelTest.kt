package com.verygoodventures.genui.app.canvas

import androidx.lifecycle.ViewModelProvider
import androidx.lifecycle.ViewModelStore
import androidx.lifecycle.viewmodel.initializer
import androidx.lifecycle.viewmodel.viewModelFactory
import com.verygoodventures.genui.agentapi.AgentEvent
import com.verygoodventures.genui.app.AgentSessionFactory
import com.verygoodventures.genui.app.a2ui.UrlOpener
import com.verygoodventures.genui.app.helpers.FakeAgent
import com.verygoodventures.genui.app.helpers.await
import com.verygoodventures.genui.app.helpers.settle
import com.verygoodventures.genui.app.helpers.textSurface
import com.verygoodventures.genui.app.ui.AgentFailure
import io.ktor.http.HttpMethod
import java.io.IOException
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.runBlocking
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.jsonObject
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class CanvasViewModelTest {
    private val appJob = Job()
    private val store = ViewModelStore()

    @After
    fun tearDown() {
        store.clear()
        appJob.cancel()
    }

    private fun viewModel(fake: FakeAgent): CanvasViewModel {
        val factory = viewModelFactory {
            initializer {
                CanvasViewModel(
                    AgentSessionFactory(fake.client),
                    UrlOpener { },
                    CoroutineScope(Dispatchers.Default + appJob)
                )
            }
        }
        return ViewModelProvider.create(store, factory)[CanvasViewModel::class]
    }

    private fun CanvasViewModel.send(prompt: String) {
        onPromptChange(prompt)
        send()
    }

    private val CanvasViewModel.surfaceIds get() = surfaces.value.map { it.id }

    @Test
    fun `sends the prompt and builds the UI the agent streams`() {
        val fake = FakeAgent(
            listOf(
                listOf(AgentEvent.Text("Here you go"), AgentEvent.Reset) + textSurface("s1", "Hello") + AgentEvent.Done
            )
        )
        val vm = viewModel(fake)

        vm.send("a greeting")
        await { vm.surfaceIds == listOf("s1") && vm.state.value.done }

        assertEquals("""{"agentId":"ui-generator","protocol":"0.9"}""", fake.received.first().body.toString())
        assertEquals("""{"text":"a greeting"}""", fake.messages.single().body.toString())
        assertNull(vm.state.value.error)
    }

    @Test
    fun `does nothing for a blank prompt`() {
        val fake = FakeAgent()
        val vm = viewModel(fake)

        vm.send("   ")
        settle()

        assertTrue(fake.received.isEmpty())
        assertEquals(false, vm.state.value.showingResult)
    }

    @Test
    fun `shows the error and the UI that was valid before it`() {
        val fake = FakeAgent(
            listOf(
                listOf(
                    AgentEvent.Error("VALIDATION_FAILED", "Unknown component", textSurface("s1", "Partial UI")),
                    AgentEvent.Done
                )
            )
        )
        val vm = viewModel(fake)

        vm.send("x")
        await { vm.surfaceIds == listOf("s1") && vm.state.value.error != null }

        assertEquals(AgentFailure.Reported("VALIDATION_FAILED", "Unknown component"), vm.state.value.error)
    }

    @Test
    fun `reports what the renderer rejects`() {
        val bad = Json.parseToJsonElement(
            """{"version":"v0.9","updateComponents":{"surfaceId":"s1","components":[{"id":"root","component":"Foo"}]}}"""
        ).jsonObject
        val fake = FakeAgent(listOf(textSurface("s1", "x").take(1) + AgentEvent.A2ui(bad) + AgentEvent.Done))
        val vm = viewModel(fake)

        vm.send("x")
        await { vm.state.value.error != null }

        assertTrue((vm.state.value.error as AgentFailure.Reported).code == "VALIDATION_FAILED")
    }

    @Test
    fun `an unreachable server becomes an offline failure`() {
        val fake = FakeAgent().apply { failure = { IOException("offline") } }
        val vm = viewModel(fake)

        vm.send("x")
        await { vm.state.value.error != null }

        assertEquals(AgentFailure.Offline, vm.state.value.error)
        assertTrue(vm.state.value.done)
    }

    @Test
    fun `Back clears the UI, resets the session, keeps the prompt and starts over`() {
        val fake = FakeAgent(listOf(textSurface("s1", "First"), textSurface("s1", "Second")))
        val vm = viewModel(fake)
        vm.send("one")
        await { vm.surfaceIds == listOf("s1") }

        vm.back()
        await { fake.received.last().path.endsWith("/reset") && vm.surfaces.value.isEmpty() }

        assertEquals(false, vm.state.value.showingResult)
        assertEquals("one", vm.state.value.prompt)

        vm.send("two")
        await { vm.surfaceIds == listOf("s1") }
        assertEquals(2, fake.messages.size)
    }

    @Test
    fun `ignores what arrives after Back`() {
        val fake = FakeAgent(listOf(textSurface("s2", "Next answer")))
        val held = fake.hold()
        val vm = viewModel(fake)
        vm.send("one")
        await { fake.messages.isNotEmpty() }
        runBlocking { held.emit(*textSurface("s1", "Early").toTypedArray()) }
        await { vm.surfaceIds == listOf("s1") }

        vm.back()
        runBlocking {
            held.emit(*textSurface("s1", "Late").toTypedArray())
            held.emit(AgentEvent.Done)
            held.end()
        }
        settle()
        assertTrue(vm.surfaces.value.isEmpty())
        assertEquals(false, vm.state.value.done)

        vm.send("two")
        await { vm.surfaceIds == listOf("s2") }
    }

    @Test
    fun `stops painting when it is closed mid-answer`() {
        val fake = FakeAgent()
        val held = fake.hold()
        val vm = viewModel(fake)
        vm.send("one")
        await { fake.messages.isNotEmpty() }

        store.clear()
        runBlocking {
            held.emit(*textSurface("s1", "Too late").toTypedArray())
            held.end()
        }
        settle()

        assertTrue(vm.surfaces.value.isEmpty())
    }

    @Test
    fun `ends the server session after the ViewModel is cleared`() {
        val fake = FakeAgent(listOf(textSurface("s1", "First")))
        val vm = viewModel(fake)
        vm.send("one")
        await { vm.surfaceIds == listOf("s1") }

        store.clear()
        await { fake.received.last().method == HttpMethod.Delete }

        assertEquals("/v1/sessions/s1", fake.received.last().path)
    }

    @Test
    fun `the next Send waits for a pending reset`() {
        val gate = CompletableDeferred<Unit>()
        val fake = FakeAgent(listOf(textSurface("s1", "First"), textSurface("s1", "Second") + AgentEvent.Done))
            .apply { resetGate = gate }
        val vm = viewModel(fake)
        vm.send("one")
        await { vm.surfaceIds == listOf("s1") }

        vm.back()
        vm.send()
        settle()
        assertEquals(1, fake.messages.size)

        gate.complete(Unit)
        await { fake.messages.size == 2 }
        await { vm.surfaceIds == listOf("s1") && vm.state.value.done }
    }

    @Test
    fun `an answer without UI says so once it is done`() {
        val fake = FakeAgent(listOf(listOf(AgentEvent.Text("Sorry"), AgentEvent.Done)))
        val vm = viewModel(fake)

        vm.send("x")
        await { vm.state.value.done }

        assertTrue(vm.surfaces.value.isEmpty())
        assertNull(vm.state.value.error)
    }

    @Suppress("unused")
    private fun json(text: String): JsonObject = Json.parseToJsonElement(text).jsonObject
}
