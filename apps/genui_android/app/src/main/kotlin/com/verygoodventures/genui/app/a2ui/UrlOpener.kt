package com.verygoodventures.genui.app.a2ui

import android.content.Context
import android.content.Intent
import android.net.Uri
import androidx.browser.customtabs.CustomTabsIntent
import androidx.core.net.toUri

/** Opens the links an agent asks for: https only, so `intent:` and `file:` links never run. */
class UrlOpener(private val launch: (Uri) -> Unit) {
    /** Returns whether [url] was opened. */
    fun open(url: String): Boolean {
        val uri = url.toUri()
        if (!uri.scheme.equals("https", ignoreCase = true) || uri.host.isNullOrEmpty()) return false
        launch(uri)
        return true
    }

    companion object {
        /** Opens links in a Custom Tab; the new-task flag lets an application context launch it. */
        fun customTabs(context: Context) = UrlOpener { uri ->
            val intent = CustomTabsIntent.Builder().build().intent
            intent.data = uri
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            context.startActivity(intent)
        }
    }
}
