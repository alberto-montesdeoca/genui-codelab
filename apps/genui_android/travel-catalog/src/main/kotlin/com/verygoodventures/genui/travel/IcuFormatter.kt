package com.verygoodventures.genui.travel

import android.icu.text.MessageFormat
import androidx.a2ui.model.catalog.functions.A2uiMessageFormatter
import java.util.Locale

/** Formats ICU message patterns, such as plurals, with the platform's ICU. */
internal object IcuFormatter : A2uiMessageFormatter {
    override fun format(pattern: String, locale: Locale, arguments: Map<String, Any>): String =
        MessageFormat(pattern, locale).format(arguments)
}
