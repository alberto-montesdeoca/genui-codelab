package com.verygoodventures.genui.app.chat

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
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.runBlocking
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.jsonObject
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class ChatViewModelTest {
    private val appJob = Job()
    private val store = ViewModelStore()

    @After
    fun tearDown() {
        store.clear()
        appJob.cancel()
    }

    private fun viewModel(fake: FakeAgent, kind: ChatKind = ChatKind.CHAT): ChatViewModel {
        val factory = viewModelFactory {
            initializer {
                ChatViewModel(
                    kind,
                    AgentSessionFactory(fake.client),
                    UrlOpener { },
                    CoroutineScope(Dispatchers.Default + appJob)
                )
            }
        }
        return ViewModelProvider.create(store, factory)[ChatViewModel::class]
    }

    private fun ChatViewModel.send(text: String) {
        onPromptChange(text)
        send()
    }

    private val ChatViewModel.turns get() = state.value.turns

    private fun ChatViewModel.finished() = !state.value.generating && turns.isNotEmpty()

    @Test
    fun `joins the text and keeps the surface in order`() {
        val fake = FakeAgent(
            listOf(
                listOf(AgentEvent.Text("Sure, "), AgentEvent.Text("here it is")) +
                    textSurface("s1", "A surface") +
                    listOf(AgentEvent.Text("Bye"), AgentEvent.Done)
            )
        )
        val vm = viewModel(fake)

        vm.send("show me something")
        await { vm.finished() }

        val turn = vm.turns.single()
        assertEquals("show me something", turn.prompt)
        assertEquals(
            listOf(ChatPart.Text("Sure, here it is"), ChatPart.Surface("s1"), ChatPart.Text("Bye")),
            turn.parts
        )
        await { turn.surfaces.value.map { it.id } == listOf("s1") }
        assertEquals("""{"agentId":"chat","protocol":"0.9"}""", fake.received.first().body.toString())
        assertEquals("""{"text":"show me something"}""", fake.messages.single().body.toString())
        assertEquals("", vm.state.value.prompt)
    }

    @Test
    fun `does nothing for an empty message`() {
        val fake = FakeAgent()
        val vm = viewModel(fake)

        vm.send("  ")
        settle()

        assertTrue(fake.received.isEmpty())
    }

    @Test
    fun `drops the answer so far when the server retries`() {
        val fake = FakeAgent(
            listOf(
                listOf(AgentEvent.Text("First try")) + textSurface("s1", "Broken") + AgentEvent.Reset +
                    AgentEvent.Text("Second try") + textSurface("s1", "Good") + AgentEvent.Done
            )
        )
        val vm = viewModel(fake)

        vm.send("x")
        await { vm.finished() }

        val turn = vm.turns.single()
        assertEquals(listOf(ChatPart.Text("Second try"), ChatPart.Surface("s1")), turn.parts)
        assertEquals(1, turn.retries)
        await { turn.surfaces.value.map { it.id } == listOf("s1") }
    }

    @Test
    fun `keeps the error and what was valid before it`() {
        val partial = listOf<AgentEvent>(AgentEvent.Text("Almost")) + textSurface("s1", "Kept")
        val fake = FakeAgent(
            listOf(listOf(AgentEvent.Error("VALIDATION_FAILED", "Unknown component", partial), AgentEvent.Done))
        )
        val vm = viewModel(fake)

        vm.send("x")
        await { vm.finished() }

        val turn = vm.turns.single()
        assertEquals(AgentFailure.Reported("VALIDATION_FAILED", "Unknown component"), turn.error)
        assertEquals(listOf(ChatPart.Text("Almost"), ChatPart.Surface("s1")), turn.parts)
        assertEquals(0, turn.retries)
    }

    @Test
    fun `an unreachable server becomes an offline failure`() {
        val vm = viewModel(FakeAgent().apply { failure = { IOException("offline") } })

        vm.send("x")
        await { vm.finished() }

        assertEquals(AgentFailure.Offline, vm.turns.single().error)
    }

    @Test
    fun `a component action becomes a hidden turn and gets its answer`() {
        val fake = FakeAgent(
            listOf(
                listOf(AgentEvent.Text("hi"), AgentEvent.Done),
                listOf(AgentEvent.Text("You picked one"), AgentEvent.Done)
            )
        )
        val vm = viewModel(fake)
        vm.send("x")
        await { vm.finished() }

        vm.sendAction(
            Json.parseToJsonElement(
                """{"version":"v0.9","action":{"name":"pick","surfaceId":"s1","sourceComponentId":"root",""" +
                    """"timestamp":"2026-01-01T00:00:00.000Z","context":{"picked":"one"}}}"""
            ).jsonObject
        )
        await { vm.turns.size == 2 && vm.finished() }

        assertEquals(1, fake.actions.size)
        assertTrue(fake.actions.single().body.toString().contains(""""picked":"one""""))
        val hidden = vm.turns.last()
        assertTrue(hidden.hidden)
        assertEquals(listOf(ChatPart.Text("You picked one")), hidden.parts)
    }

    @Test
    fun `ignores messages and actions while it is answering`() {
        val fake = FakeAgent()
        val held = fake.hold()
        val vm = viewModel(fake)

        vm.send("first")
        await { fake.messages.isNotEmpty() }
        assertTrue(vm.state.value.generating)
        vm.send("second")
        vm.sendAction(Json.parseToJsonElement("""{"version":"v0.9","action":{"name":"late"}}""").jsonObject)
        settle()
        assertEquals(1, fake.messages.size)
        assertEquals(0, fake.actions.size)
        assertEquals(1, vm.turns.size)

        runBlocking {
            held.emit(AgentEvent.Done)
            held.end()
        }
        await { !vm.state.value.generating }
    }

    @Test
    fun `keeps what arrived when the connection drops`() {
        val fake = FakeAgent()
        val held = fake.hold()
        val vm = viewModel(fake)
        vm.send("x")
        await { fake.messages.isNotEmpty() }

        runBlocking { held.emit(AgentEvent.Text("Half an answer")) }
        await { vm.turns.single().parts.isNotEmpty() }
        held.fail(IOException("dropped"))
        await { vm.finished() }

        val turn = vm.turns.single()
        assertEquals(listOf(ChatPart.Text("Half an answer")), turn.parts)
        assertEquals(AgentFailure.Offline, turn.error)
    }

    @Test
    fun `starts a new session when the server forgot it`() {
        val fake = FakeAgent(
            listOf(
                listOf(AgentEvent.Text("First answer"), AgentEvent.Done),
                listOf(AgentEvent.Text("Second answer"), AgentEvent.Done)
            )
        )
        val vm = viewModel(fake)
        vm.send("one")
        await { vm.finished() }
        fake.forgetSession()

        vm.send("two")
        await { vm.turns.size == 2 && vm.finished() }

        assertEquals(listOf(ChatPart.Text("Second answer")), vm.turns.last().parts)
        assertEquals(2, fake.received.count { it.path == "/v1/sessions" })
    }

    @Test
    fun `the travel chat talks to the travel agent`() {
        val fake = FakeAgent(listOf(listOf(AgentEvent.Done)))
        val vm = viewModel(fake, ChatKind.TRAVEL)

        vm.send("Lisbon")
        await { vm.finished() }

        assertEquals("""{"agentId":"travel","protocol":"0.9"}""", fake.received.first().body.toString())
    }

    @Test
    fun `ends the server session after the ViewModel is cleared`() {
        val fake = FakeAgent(listOf(listOf(AgentEvent.Text("hi"), AgentEvent.Done)))
        val vm = viewModel(fake)
        vm.send("x")
        await { vm.finished() }

        store.clear()
        await { fake.received.last().method == HttpMethod.Delete }
    }

    @Test
    fun `a confirmation celebrates once`() {
        val vm = viewModel(FakeAgent(), ChatKind.TRAVEL)
        val scope = Any()

        assertTrue(vm.firstShow(scope))
        assertFalse(vm.firstShow(scope))
        assertTrue(vm.firstShow(Any()))
    }
}
