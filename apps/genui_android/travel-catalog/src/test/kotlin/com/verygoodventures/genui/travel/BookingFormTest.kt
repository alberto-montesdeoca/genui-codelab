package com.verygoodventures.genui.travel

import androidx.compose.ui.test.assertIsEnabled
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.hasSetTextAction
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performTextClearance
import androidx.compose.ui.test.performTextInput
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class BookingFormTest : TravelTestBase() {
    private val form = """{"id":"root","component":"BookingForm","title":"Passenger","submitLabel":"Book now",""" +
        """"name":{"path":"/b/name"},"email":{"path":"/b/email"},"travelers":{"path":"/b/travelers"},""" +
        """"action":{"event":{"name":"book","context":{"name":{"path":"/b/name"},"email":{"path":"/b/email"},""" +
        """"travelers":{"path":"/b/travelers"}}}}}"""
    private val data = """{"b":{"name":"","email":"","travelers":"1"}}"""

    private fun field(label: String) = compose.onNode(hasSetTextAction() and hasText(label, substring = true))

    @Test
    fun `enables submit only for valid input`() {
        show(form, data)
        awaitText("Book now")
        compose.onNodeWithText("Book now").assertIsNotEnabled()

        field("Full name").performTextInput("Ada")
        field("Email").performTextInput("ada.example.com")
        compose.onNodeWithText("Book now").assertIsNotEnabled()
        field("Email").performTextClearance()
        field("Email").performTextInput("ada@example.com")
        compose.onNodeWithText("Book now").assertIsEnabled()

        field("Travelers").performTextClearance()
        compose.onNodeWithText("Book now").assertIsNotEnabled()
        field("Travelers").performTextInput("0")
        compose.onNodeWithText("Book now").assertIsNotEnabled()
        field("Travelers").performTextClearance()
        field("Travelers").performTextInput("2")
        compose.onNodeWithText("Book now").assertIsEnabled()
    }

    @Test
    fun `writes every edit and dispatches the action on submit`() {
        show(form, data)
        awaitText("Book now")

        field("Full name").performTextInput("Ada Lovelace")
        field("Email").performTextInput("ada@example.com")
        field("Travelers").performTextClearance()
        field("Travelers").performTextInput("2")
        compose.onNodeWithText("Book now").performClick()

        val action = awaitAction()
        assertEquals("book", action.type)
        assertEquals(mapOf("name" to "Ada Lovelace", "email" to "ada@example.com", "travelers" to "2"), action.context)
    }

    @Test
    fun `reads the initial values once`() {
        show(form, """{"b":{"name":"Grace","email":"grace@example.com","travelers":"3"}}""")
        awaitText("Grace")
        compose.onNodeWithText("Book now").assertIsEnabled()

        feed("""{"version":"v0.9","updateDataModel":{"surfaceId":"trip","path":"/b/name","value":"Someone else"}}""")
        compose.waitForIdle()

        assertTrue(compose.onAllNodesWithTextCount("Someone else") == 0)
        awaitText("Grace")
    }

    private fun androidx.compose.ui.test.junit4.ComposeContentTestRule.onAllNodesWithTextCount(text: String) =
        onAllNodes(hasText(text)).fetchSemanticsNodes().size
}
