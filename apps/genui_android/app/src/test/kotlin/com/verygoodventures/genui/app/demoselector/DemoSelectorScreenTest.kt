package com.verygoodventures.genui.app.demoselector

import androidx.compose.ui.test.junit4.v2.createComposeRule
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.navigation3.runtime.NavKey
import com.verygoodventures.genui.app.navigation.Canvas
import com.verygoodventures.genui.app.navigation.Chat
import com.verygoodventures.genui.app.navigation.HelloA2ui
import com.verygoodventures.genui.app.navigation.TravelBooking
import com.verygoodventures.genui.app.ui.theme.GenUiTheme
import org.junit.Assert.assertEquals
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class DemoSelectorScreenTest {
    @get:Rule
    val compose = createComposeRule()

    private val opened = mutableListOf<NavKey>()

    @Test
    fun `each tile opens its route`() {
        compose.setContent { GenUiTheme { DemoSelectorScreen(onOpen = { opened += it }) } }

        listOf(
            "Hello A2UI" to HelloA2ui,
            "Generator: canvas" to Canvas,
            "Generator: chat" to Chat,
            "Travel booking" to TravelBooking
        ).forEach { (title, route) ->
            compose.onNodeWithText(title).performClick()
            assertEquals(route, opened.last())
        }
        assertEquals(4, opened.size)
    }

    @Test
    fun `shows the title and the subtitles`() {
        compose.setContent { GenUiTheme { DemoSelectorScreen(onOpen = {}) } }

        compose.onNodeWithText("A2UI demos").assertExists()
        compose.onNodeWithText("Gemini builds one UI from a prompt, streamed").assertExists()
    }
}
