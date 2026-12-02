package com.verygoodventures.genui.app.hello

import androidx.compose.ui.test.hasSetTextAction
import androidx.compose.ui.test.isToggleable
import androidx.compose.ui.test.junit4.v2.createComposeRule
import androidx.compose.ui.test.onAllNodesWithText
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performTextInput
import com.verygoodventures.genui.app.a2ui.UrlOpener
import com.verygoodventures.genui.app.ui.theme.GenUiTheme
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class HelloA2uiScreenTest {
    @get:Rule
    val compose = createComposeRule()

    private var backs = 0

    private fun show() {
        compose.setContent { GenUiTheme { HelloA2uiScreen(UrlOpener { }, onBack = { backs++ }) } }
        awaitText("Hello, A2UI!")
    }

    @Test
    fun `renders the form`() {
        show()

        awaitText("Submit")
        compose.onNode(hasSetTextAction()).assertExists()
        compose.onNode(isToggleable()).assertExists()
        assertTrue(compose.onAllNodesWithText("Hello A2UI").fetchSemanticsNodes().isNotEmpty())
    }

    @Test
    fun `shows a snackbar with the form data on submit`() {
        show()

        compose.onNode(hasSetTextAction()).performTextInput("Ada")
        compose.onNode(isToggleable()).performClick()
        compose.onNodeWithText("Submit").performClick()

        awaitText("Hi Ada! Accepted: true")
    }

    @Test
    fun `back goes back`() {
        show()

        compose.onNodeWithContentDescription("Back").performClick()

        assertTrue(backs == 1)
    }

    private fun awaitText(text: String) = compose.waitUntil(5_000) {
        compose.onAllNodesWithText(text).fetchSemanticsNodes().isNotEmpty()
    }
}
