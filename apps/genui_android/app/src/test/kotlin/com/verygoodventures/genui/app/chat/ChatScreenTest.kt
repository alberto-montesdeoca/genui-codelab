package com.verygoodventures.genui.app.chat

import androidx.activity.ComponentActivity
import androidx.compose.ui.test.assertIsEnabled
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.click
import androidx.compose.ui.test.hasScrollAction
import androidx.compose.ui.test.hasSetTextAction
import androidx.compose.ui.test.junit4.v2.createAndroidComposeRule
import androidx.compose.ui.test.onAllNodesWithTag
import androidx.compose.ui.test.onAllNodesWithText
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollToIndex
import androidx.compose.ui.test.performTextInput
import androidx.compose.ui.test.performTouchInput
import androidx.lifecycle.ViewModelProvider
import androidx.lifecycle.ViewModelStore
import androidx.lifecycle.viewmodel.initializer
import androidx.lifecycle.viewmodel.viewModelFactory
import com.verygoodventures.genui.agentapi.AgentEvent
import com.verygoodventures.genui.app.AgentSessionFactory
import com.verygoodventures.genui.app.a2ui.UrlOpener
import com.verygoodventures.genui.app.helpers.FakeAgent
import com.verygoodventures.genui.app.helpers.buttonSurface
import com.verygoodventures.genui.app.helpers.confirmationSurface
import com.verygoodventures.genui.app.helpers.settle
import com.verygoodventures.genui.app.helpers.textSurface
import com.verygoodventures.genui.app.ui.theme.GenUiTheme
import java.io.IOException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.runBlocking
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

// The test tag of the confetti layer in :travel-catalog.
private const val CONFETTI_TAG = "confetti"

@RunWith(RobolectricTestRunner::class)
class ChatScreenTest {
    @get:Rule
    val compose = createAndroidComposeRule<ComponentActivity>()

    private val appJob = Job()
    private val store = ViewModelStore()
    private var backs = 0

    @After
    fun tearDown() {
        store.clear()
        appJob.cancel()
    }

    private fun show(fake: FakeAgent, kind: ChatKind = ChatKind.CHAT): ChatViewModel {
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
        val viewModel = ViewModelProvider.create(store, factory)[ChatViewModel::class]
        compose.setContent { GenUiTheme { ChatScreen(viewModel, onBack = { backs++ }) } }
        return viewModel
    }

    private fun send(text: String) {
        compose.onNode(hasSetTextAction()).performTextInput(text)
        compose.onNodeWithContentDescription("Send").performClick()
    }

    private fun awaitText(text: String) = compose.waitUntil(5_000) {
        compose.onAllNodesWithText(text).fetchSemanticsNodes().isNotEmpty()
    }

    private fun awaitGone(text: String) = compose.waitUntil(5_000) {
        compose.onAllNodesWithText(text).fetchSemanticsNodes().isEmpty()
    }

    @Test
    fun `shows the prompt, the text and the UI of the answer`() {
        val fake = FakeAgent(
            listOf(
                listOf(AgentEvent.Text("Sure, "), AgentEvent.Text("here it is")) +
                    textSurface("s1", "A surface") + AgentEvent.Done
            )
        )
        show(fake)

        send("show me something")

        awaitText("show me something")
        awaitText("Sure, here it is")
        awaitText("A surface")
    }

    @Test
    fun `shows the title and the hint`() {
        show(FakeAgent())

        compose.onNodeWithText("Generator: chat").assertExists()
        compose.onNodeWithText("Ask for a UI").assertExists()
    }

    @Test
    fun `an empty message sends nothing`() {
        val fake = FakeAgent()
        show(fake)

        compose.onNodeWithContentDescription("Send").performClick()
        settle()

        assertTrue(fake.received.isEmpty())
    }

    @Test
    fun `drops the answer so far and counts the retry`() {
        val fake = FakeAgent(
            listOf(
                listOf(AgentEvent.Text("First try")) + textSurface("s1", "Broken surface") + AgentEvent.Reset +
                    AgentEvent.Text("Second try") + textSurface("s1", "Good surface") + AgentEvent.Done
            )
        )
        show(fake)

        send("x")

        awaitText("Good surface")
        awaitText("Retried 1")
        awaitGone("First try")
        awaitGone("Broken surface")
    }

    @Test
    fun `shows the error and what was valid before it`() {
        val partial = listOf<AgentEvent>(AgentEvent.Text("Almost")) + textSurface("s1", "Kept")
        val fake = FakeAgent(
            listOf(listOf(AgentEvent.Error("VALIDATION_FAILED", "Unknown component", partial), AgentEvent.Done))
        )
        show(fake)

        send("x")

        awaitText("VALIDATION_FAILED: Unknown component")
        awaitText("Almost")
        awaitText("Kept")
        assertTrue(compose.onAllNodesWithText("Retried", substring = true).fetchSemanticsNodes().isEmpty())
    }

    @Test
    fun `an unreachable server shows a localized message`() {
        show(FakeAgent().apply { failure = { IOException("offline") } })

        send("x")

        awaitText("Can't reach the server")
    }

    @Test
    fun `a component sends its action and the answer shows`() {
        val fake = FakeAgent(
            listOf(
                buttonSurface("s1", "Pick one", "pick") + AgentEvent.Done,
                listOf(AgentEvent.Text("You picked one"), AgentEvent.Done)
            )
        )
        show(fake)
        send("x")
        awaitText("Pick one")
        compose.waitForIdle()
        settle()

        compose.onNodeWithText("Pick one").performClick()

        awaitText("You picked one")
        val action = fake.actions.single().body.toString()
        assertTrue(action, action.contains(""""name":"pick"""") && action.contains(""""picked":"one""""))
        // Only the prompt is a bubble of the user.
        assertEquals(1, compose.onAllNodesWithText("x").fetchSemanticsNodes().size)
    }

    @Test
    fun `components and the send button wait while it is answering`() {
        val fake = FakeAgent()
        val held = fake.hold()
        show(fake)
        send("x")
        runBlocking { held.emit(*buttonSurface("s1", "Pick one", "pick").toTypedArray()) }
        awaitText("Pick one")

        compose.onNodeWithContentDescription("Send").assertIsNotEnabled()
        compose.onNodeWithText("Pick one").performTouchInput { click() }
        settle()
        assertEquals(0, fake.actions.size)

        runBlocking {
            held.emit(AgentEvent.Done)
            held.end()
        }
        compose.waitUntil(5_000) {
            runCatching { compose.onNodeWithContentDescription("Send").assertIsEnabled() }.isSuccess
        }
    }

    @Test
    fun `offers a jump to the latest when the user scrolled away`() {
        val long = (1..80).joinToString("\n") { "line$it" }
        val fake = FakeAgent(
            listOf(
                listOf(AgentEvent.Text(long), AgentEvent.Done),
                listOf(AgentEvent.Text("Newest"), AgentEvent.Done)
            )
        )
        show(fake)
        send("one")
        awaitText("one")
        settle()

        compose.onNode(hasScrollAction()).performScrollToIndex(0)
        settle()
        send("two")
        settle(600)

        awaitText("Jump to latest")
        compose.onNodeWithText("Jump to latest").performClick()
        compose.waitUntil(5_000) { compose.onAllNodesWithText("Jump to latest").fetchSemanticsNodes().isEmpty() }
    }

    @Test
    fun `back leaves the screen`() {
        show(FakeAgent())

        compose.onNodeWithContentDescription("Back").performClick()

        assertEquals(1, backs)
    }

    @Test
    fun `the stream survives an activity recreation`() {
        val fake = FakeAgent()
        val held = fake.hold()
        val vm = show(fake)
        send("x")
        awaitText("x")

        compose.activityRule.scenario.recreate()
        compose.setContent { GenUiTheme { ChatScreen(vm, onBack = {}) } }
        runBlocking {
            held.emit(AgentEvent.Text("Still here"))
            held.emit(AgentEvent.Done)
            held.end()
        }

        awaitText("Still here")
        assertEquals(1, fake.messages.size)
    }

    @Test
    fun `a confirmation celebrates once, not again after scrolling or rotation`() {
        val filler = (1..80).joinToString("\n") { "filler$it" }
        val fake = FakeAgent(
            listOf(
                confirmationSurface("s1", "Your trip is booked!") + AgentEvent.Done,
                listOf(AgentEvent.Text(filler), AgentEvent.Done)
            )
        )
        val vm = show(fake, ChatKind.TRAVEL)
        send("book")
        awaitText("Your trip is booked!")
        compose.waitUntil(5_000) { confetti() == 1 }

        send("more")
        awaitText("more")
        settle()
        // Scrolling away and back.
        compose.onNode(hasScrollAction()).performScrollToIndex(1)
        settle()
        compose.onNode(hasScrollAction()).performScrollToIndex(0)
        awaitText("Your trip is booked!")
        settle()
        // Still the one burst of the first show, not a second.
        assertEquals(1, confetti())

        compose.activityRule.scenario.recreate()
        compose.setContent { GenUiTheme { ChatScreen(vm, onBack = {}) } }
        awaitText("Your trip is booked!")
        settle()
        assertEquals(0, confetti())
    }

    private fun confetti() = compose.onAllNodesWithTag(CONFETTI_TAG).fetchSemanticsNodes().size
}
