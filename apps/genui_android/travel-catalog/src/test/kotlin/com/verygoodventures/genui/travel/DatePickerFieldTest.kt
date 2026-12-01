package com.verygoodventures.genui.travel

import androidx.compose.ui.semantics.SemanticsActions
import androidx.compose.ui.test.hasClickAction
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performSemanticsAction
import java.util.Calendar
import java.util.TimeZone
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

private val UTC = TimeZone.getTimeZone("UTC")

private fun utc(year: Int, month: Int, day: Int): Long = Calendar.getInstance(UTC).apply {
    clear()
    set(year, month - 1, day)
}.timeInMillis

class DateRulesTest {
    private val today = utc(2026, 6, 15)

    @Test
    fun `parses and formats YYYY-MM-DD`() {
        assertEquals(utc(2026, 12, 1), parseIsoDate("2026-12-01"))
        assertEquals("2026-12-01", formatIsoDate(utc(2026, 12, 1)))
    }

    @Test
    fun `rejects text that is not a date`() {
        for (text in listOf(
            "",
            "2026-13-01",
            "2026-02-30",
            "2026-1-1",
            "tomorrow"
        )) {
            assertNull(text, parseIsoDate(text))
        }
    }

    @Test
    fun `defaults to a year back and three years ahead`() {
        assertEquals(utc(2025, 6, 15)..utc(2029, 6, 15), dateRange(null, null, today))
    }

    @Test
    fun `uses min and max when given`() {
        assertEquals(utc(2026, 7, 1)..utc(2026, 7, 31), dateRange("2026-07-01", "2026-07-31", today))
        assertEquals(utc(2026, 7, 1)..utc(2029, 6, 15), dateRange("2026-07-01", null, today))
    }

    @Test
    fun `ignores min after max`() {
        assertEquals(dateRange(null, null, today), dateRange("2026-08-01", "2026-07-01", today))
    }
}

@RunWith(RobolectricTestRunner::class)
class DatePickerFieldTest : TravelTestBase() {
    private val picker = """{"id":"root","component":"DatePicker","label":"Departure","value":{"path":"/d"},""" +
        """"action":{"event":{"name":"dated","context":{"date":{"path":"/d"}}}}}"""

    @Test
    fun `shows the label and the value`() {
        show(picker, data = """{"d":"2026-09-10"}""")

        awaitText("2026-09-10")
        awaitText("Departure")
    }

    @Test
    fun `asks for a date while it has none`() {
        show(picker, data = """{"d":""}""")

        awaitText("Select a date")
    }

    @Test
    fun `writes the picked date, then dispatches the action`() {
        show(picker, data = """{"d":""}""")
        awaitText("Select a date")

        compose.onNodeWithText("Select a date").performClick()
        compose.waitUntil(TIMEOUT) { compose.onAllNodes(hasText("OK")).fetchSemanticsNodes().isNotEmpty() }
        // Touches cannot reach a dialog window under Robolectric, so click through semantics.
        compose.onNode(
            hasText(" 15, ", substring = true) and hasClickAction()
        ).performSemanticsAction(SemanticsActions.OnClick)
        compose.onNodeWithText("OK").performSemanticsAction(SemanticsActions.OnClick)

        val action = awaitAction()
        assertEquals("dated", action.type)
        val date = action.context["date"] as String
        assertEquals("15", date.takeLast(2))
    }
}
