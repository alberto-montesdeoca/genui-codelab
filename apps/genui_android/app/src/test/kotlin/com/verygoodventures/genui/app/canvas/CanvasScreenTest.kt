package com.verygoodventures.genui.app.canvas

import androidx.activity.ComponentActivity
import androidx.activity.enableEdgeToEdge
import androidx.compose.ui.semantics.ProgressBarRangeInfo
import androidx.compose.ui.test.hasProgressBarRangeInfo
import androidx.compose.ui.test.hasSetTextAction
import androidx.compose.ui.test.junit4.v2.createAndroidComposeRule
import androidx.compose.ui.test.onAllNodesWithText
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performTextInput
import androidx.core.graphics.Insets
import androidx.core.view.ViewCompat
import androidx.core.view.WindowInsetsCompat
import androidx.lifecycle.ViewModelProvider
import androidx.lifecycle.ViewModelStore
import androidx.lifecycle.viewmodel.initializer
import androidx.lifecycle.viewmodel.viewModelFactory
import com.verygoodventures.genui.agentapi.AgentEvent
import com.verygoodventures.genui.app.AgentSessionFactory
import com.verygoodventures.genui.app.a2ui.UrlOpener
import com.verygoodventures.genui.app.helpers.FakeAgent
import com.verygoodventures.genui.app.helpers.settle
import com.verygoodventures.genui.app.helpers.textSurface
import com.verygoodventures.genui.app.ui.theme.GenUiTheme
import java.io.IOException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class CanvasScreenTest {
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

    private fun show(fake: FakeAgent) {
        val factory = viewModelFactory {
            initializer {
                CanvasViewModel(
                    AgentSessionFactory(fake.client),
                    UrlOpener {
                    },
                    CoroutineScope(Dispatchers.Default + appJob)
                )
            }
        }
        val viewModel = ViewModelProvider.create(store, factory)[CanvasViewModel::class]
        compose.runOnUiThread { compose.activity.enableEdgeToEdge() }
        compose.setContent { GenUiTheme { CanvasScreen(viewModel, onBack = { backs++ }) } }
    }

    private fun send(prompt: String) {
        compose.onNode(hasSetTextAction()).performTextInput(prompt)
        compose.onNodeWithText("Send").performClick()
    }

    private fun awaitText(text: String) = compose.waitUntil(5_000) {
        compose.onAllNodesWithText(text).fetchSemanticsNodes().isNotEmpty()
    }

    @Test
    fun `sends the prompt and draws the UI the agent builds`() {
        val fake = FakeAgent(listOf(textSurface("s1", "Hello canvas") + AgentEvent.Done))
        show(fake)

        send("a greeting")

        awaitText("Hello canvas")
        compose.onNodeWithText("Generated UI").assertExists()
        assertEquals("""{"text":"a greeting"}""", fake.messages.single().body.toString())
    }

    @Test
    fun `a blank prompt stays on the prompt page`() {
        val fake = FakeAgent()
        show(fake)

        compose.onNodeWithText("Send").performClick()

        compose.onNodeWithText("Describe the UI you want").assertExists()
        assertTrue(fake.received.isEmpty())
    }

    @Test
    fun `shows the error banner above the partial UI`() {
        val fake = FakeAgent(
            listOf(listOf(AgentEvent.Error("VALIDATION_FAILED", "Unknown component", textSurface("s1", "Partial UI"))))
        )
        show(fake)

        send("x")

        awaitText("VALIDATION_FAILED: Unknown component")
        awaitText("Partial UI")
    }

    @Test
    fun `an unreachable server shows a localized message`() {
        val fake = FakeAgent().apply { failure = { IOException("socket closed") } }
        show(fake)

        send("x")

        awaitText("Can't reach the server")
        assertTrue(compose.onAllNodesWithText("socket closed").fetchSemanticsNodes().isEmpty())
    }

    @Test
    fun `shows a spinner while the answer is pending`() {
        val fake = FakeAgent()
        fake.hold()
        show(fake)

        send("x")

        compose.waitUntil(5_000) {
            compose.onAllNodes(
                hasProgressBarRangeInfo(ProgressBarRangeInfo.Indeterminate)
            ).fetchSemanticsNodes().isNotEmpty()
        }
    }

    @Test
    fun `says so when the answer has no UI`() {
        val fake = FakeAgent(listOf(listOf(AgentEvent.Text("Sorry"), AgentEvent.Done)))
        show(fake)

        send("x")

        awaitText("No UI in this answer")
    }

    @Test
    fun `the app bar Back starts over and keeps the prompt`() {
        val fake = FakeAgent(listOf(textSurface("s1", "First") + AgentEvent.Done))
        show(fake)
        send("one")
        awaitText("First")

        compose.onNodeWithContentDescription("Back").performClick()

        compose.waitUntil(5_000) { compose.onAllNodesWithText("one").fetchSemanticsNodes().isNotEmpty() }
        assertTrue(compose.onAllNodesWithText("First").fetchSemanticsNodes().isEmpty())
        assertEquals(0, backs)
    }

    @Test
    fun `system back starts over instead of leaving`() {
        val fake = FakeAgent(listOf(textSurface("s1", "First") + AgentEvent.Done))
        show(fake)
        send("one")
        awaitText("First")

        compose.runOnUiThread { compose.activity.onBackPressedDispatcher.onBackPressed() }

        compose.waitUntil(5_000) { compose.onAllNodesWithText("First").fetchSemanticsNodes().isEmpty() }
        compose.onNodeWithText("Send").assertExists()
        assertEquals(0, backs)
    }

    @Test
    fun `Back on the prompt page leaves the screen`() {
        show(FakeAgent())

        compose.onNodeWithContentDescription("Back").performClick()

        assertEquals(1, backs)
    }

    @Test
    fun `the prompt bar stays above the keyboard`() {
        show(FakeAgent())
        val keyboard = 150
        val rootBottom = compose.onRoot().fetchSemanticsNode().boundsInRoot.bottom
        val before = compose.onNodeWithText("Send").fetchSemanticsNode().boundsInRoot.bottom
        assertTrue("Send ends at $before in a root of $rootBottom", before > rootBottom - keyboard)

        compose.runOnUiThread {
            val insets = WindowInsetsCompat.Builder()
                .setInsets(WindowInsetsCompat.Type.ime(), Insets.of(0, 0, 0, keyboard))
                .setVisible(WindowInsetsCompat.Type.ime(), true)
                .build()
            ViewCompat.dispatchApplyWindowInsets(compose.activity.window.decorView, insets)
        }
        settle()
        compose.waitForIdle()

        val sendBottom = compose.onNodeWithText("Send").fetchSemanticsNode().boundsInRoot.bottom
        assertTrue("Send ends at $sendBottom, the keyboard starts at ${rootBottom - keyboard}") {
            sendBottom <= rootBottom - keyboard
        }
    }

    private fun assertTrue(message: String, condition: () -> Boolean) =
        org.junit.Assert.assertTrue(message, condition())
}
