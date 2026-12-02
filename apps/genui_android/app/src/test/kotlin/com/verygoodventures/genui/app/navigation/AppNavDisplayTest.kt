package com.verygoodventures.genui.app.navigation

import androidx.activity.ComponentActivity
import androidx.compose.ui.test.junit4.v2.createAndroidComposeRule
import androidx.compose.ui.test.onAllNodesWithText
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import com.verygoodventures.genui.app.a2ui.UrlOpener
import com.verygoodventures.genui.app.ui.theme.GenUiTheme
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class AppNavDisplayTest {
    @get:Rule
    val compose = createAndroidComposeRule<ComponentActivity>()

    @Test
    fun `starts on the demo selector`() {
        show()

        compose.onNodeWithText("A2UI demos").assertExists()
    }

    @Test
    fun `opens Hello A2UI and the app bar goes back`() {
        show()

        compose.onNodeWithText("Hello A2UI").performClick()
        awaitText("Hello, A2UI!")
        compose.onNodeWithContentDescription("Back").performClick()

        awaitText("A2UI demos")
    }

    @Test
    fun `system back returns to the selector`() {
        show()

        compose.onNodeWithText("Generator: canvas").performClick()
        awaitText("Coming soon")
        compose.runOnUiThread { compose.activity.onBackPressedDispatcher.onBackPressed() }

        awaitText("A2UI demos")
    }

    @Test
    fun `the other demos open their placeholder`() {
        show()

        listOf("Generator: chat", "Travel booking").forEach { title ->
            compose.onNodeWithText(title).performClick()
            awaitText("Coming soon")
            compose.onNodeWithContentDescription("Back").performClick()
            awaitText("A2UI demos")
        }
    }

    private fun show() = compose.setContent { GenUiTheme { AppNavDisplay(UrlOpener { }) } }

    private fun awaitText(text: String) = compose.waitUntil(5_000) {
        compose.onAllNodesWithText(text).fetchSemanticsNodes().isNotEmpty()
    }
}
