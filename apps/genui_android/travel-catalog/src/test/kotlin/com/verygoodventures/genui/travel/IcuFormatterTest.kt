package com.verygoodventures.genui.travel

import java.util.Locale
import org.junit.Assert.assertEquals
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class IcuFormatterTest {
    private fun format(pattern: String, vararg arguments: Pair<String, Any>, locale: Locale = Locale.ENGLISH) =
        IcuFormatter.format(pattern, locale, mapOf(*arguments))

    @Test
    fun `substitutes arguments`() = assertEquals("Hi Ada", format("Hi {name}", "name" to "Ada"))

    @Test
    fun `picks the plural form`() {
        val pattern = "{n, plural, one {# seat} other {# seats}}"

        assertEquals("1 seat", format(pattern, "n" to 1))
        assertEquals("3 seats", format(pattern, "n" to 3))
    }

    @Test
    fun `picks the select branch`() {
        val pattern = "{kind, select, flight {Flight} other {Trip}}"

        assertEquals("Flight", format(pattern, "kind" to "flight"))
        assertEquals("Trip", format(pattern, "kind" to "hotel"))
    }

    @Test
    fun `plural rules follow the locale`() = assertEquals(
        "1 asiento",
        format("{n, plural, one {# asiento} other {# asientos}}", "n" to 1, locale = Locale.forLanguageTag("es"))
    )

    @Test
    fun `quotes escape braces`() = assertEquals("{x}", format("'{'x'}'"))
}
