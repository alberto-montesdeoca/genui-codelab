package com.verygoodventures.genui.travel

import android.provider.Settings
import androidx.compose.ui.test.hasTestTag
import org.junit.Assert.assertEquals
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment

@RunWith(RobolectricTestRunner::class)
class BookingConfirmationTest : TravelTestBase() {
    private val card = """{"id":"root","component":"BookingConfirmation","title":"Your trip is booked!",""" +
        """"details":["Lisbon","2026-09-10"],"reference":{"path":"/ref"}}"""

    private fun confetti() = compose.onAllNodes(hasTestTag(CONFETTI_TAG)).fetchSemanticsNodes().size

    @Test
    fun `shows the summary and the reference`() {
        show(card, data = """{"ref":"TRV-48213"}""")

        awaitText("Your trip is booked!")
        awaitText("Lisbon")
        awaitText("Reference: TRV-48213")
    }

    @Test
    fun `throws confetti once per confirmation`() {
        show(card, data = """{"ref":"TRV-1"}""")
        awaitText("Reference: TRV-1")
        assertEquals(1, confetti())

        feed("""{"version":"v0.9","updateDataModel":{"surfaceId":"trip","path":"/ref","value":"TRV-2"}}""")
        awaitText("Reference: TRV-2")
        // Another reference is another confirmation.
        assertEquals(2, tracker.seen.size)

        show(card, data = """{"ref":"TRV-3"}""", surfaceId = "other")
        awaitText("Reference: TRV-3")
        assertEquals(3, tracker.seen.size)
    }

    @Test
    fun `stays quiet when the tracker saw it before`() {
        val seen = tracker
        show(card, data = """{"ref":"A"}""")
        awaitText("Reference: A")
        assertEquals(1, seen.seen.size)
        assertEquals(false, seen.firstShow(seen.seen.single()))
    }

    @Test
    fun `skips confetti when animations are off`() {
        Settings.Global.putFloat(
            RuntimeEnvironment.getApplication().contentResolver,
            Settings.Global.ANIMATOR_DURATION_SCALE,
            0f
        )

        show(card, data = """{"ref":"TRV-4"}""")

        awaitText("Reference: TRV-4")
        assertEquals(0, confetti())
        assertEquals(1, tracker.seen.size)
    }
}
