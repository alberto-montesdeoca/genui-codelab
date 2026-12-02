package com.verygoodventures.genui.travel

import androidx.compose.ui.test.assertIsNotSelected
import androidx.compose.ui.test.assertIsSelected
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.isSelectable
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class OptionsCardTest : TravelTestBase() {
    private fun card(action: String = ACTION) =
        """{"id":"root","component":"OptionsCard","title":"Flights to Lisbon",""" +
            """"options":[{"value":"lx1","title":"LX 123","subtitle":"08:00","price":"120 EUR"},""" +
            """{"value":"lx2","title":"TP 456","price":"95 EUR"}],""" +
            """"selected":{"path":"/flight"}$action}"""

    @Test
    fun `lists the options with their prices`() {
        show(card(), data = """{"flight":""}""")

        awaitText("Flights to Lisbon")
        awaitText("LX 123")
        awaitText("08:00")
        awaitText("95 EUR")
    }

    @Test
    fun `is a radio group that follows the bound value`() {
        show(card(), data = """{"flight":"lx2"}""")
        awaitText("TP 456")

        compose.onNode(isSelectable() and hasText("TP 456")).assertIsSelected()
        compose.onNode(isSelectable() and hasText("LX 123")).assertIsNotSelected()
    }

    @Test
    fun `writes the choice before it dispatches the action`() {
        show(card(), data = """{"flight":""}""")
        awaitText("LX 123")

        compose.onNodeWithText("LX 123").performClick()

        val action = awaitAction()
        assertEquals("picked", action.type)
        assertEquals(mapOf("flight" to "lx1"), action.context)
        compose.onNode(isSelectable() and hasText("LX 123")).assertIsSelected()
    }

    @Test
    fun `only writes when there is no action`() {
        show(card(action = ""), data = """{"flight":""}""")
        awaitText("LX 123")

        compose.onNodeWithText("TP 456").performClick()

        compose.onNode(isSelectable() and hasText("TP 456")).assertIsSelected()
        assertTrue(outbound.isEmpty())
    }

    private companion object {
        const val ACTION = ""","action":{"event":{"name":"picked","context":{"flight":{"path":"/flight"}}}}"""
    }
}
