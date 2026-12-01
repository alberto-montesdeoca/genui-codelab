package com.verygoodventures.genui.app.a2ui

import android.content.Intent
import android.net.Uri
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.Shadows.shadowOf

@RunWith(RobolectricTestRunner::class)
class UrlOpenerTest {
    private val opened = mutableListOf<Uri>()
    private val opener = UrlOpener { opened += it }

    @Test
    fun `opens an https link`() {
        assertTrue(opener.open("https://example.com/docs?a=1"))
        assertTrue(opener.open("HTTPS://example.com"))

        assertEquals(listOf("https://example.com/docs?a=1", "HTTPS://example.com"), opened.map { it.toString() })
    }

    @Test
    fun `rejects every other link`() {
        for (url in listOf(
            "http://example.com",
            "intent://scan/#Intent;scheme=zxing;end",
            "file:///sdcard/secret.txt",
            "javascript:alert(1)",
            "https://",
            "example.com",
            ""
        )) {
            assertFalse(url, opener.open(url))
        }

        assertEquals(emptyList<Uri>(), opened)
    }

    @Test
    fun `opens a Custom Tab from an application context`() {
        val application = RuntimeEnvironment.getApplication()

        assertTrue(UrlOpener.customTabs(application).open("https://example.com"))

        val intent = shadowOf(application).nextStartedActivity
        assertEquals("https://example.com", intent.data.toString())
        assertTrue(intent.flags and Intent.FLAG_ACTIVITY_NEW_TASK != 0)
    }
}
