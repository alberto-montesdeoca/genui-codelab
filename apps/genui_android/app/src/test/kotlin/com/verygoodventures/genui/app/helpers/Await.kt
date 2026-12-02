package com.verygoodventures.genui.app.helpers

import android.os.Looper
import java.time.Duration
import org.robolectric.Shadows.shadowOf

/**
 * Waits for [condition] while running the main looper, so coroutines resumed on `Dispatchers.Main` and their
 * delays make progress under Robolectric.
 */
fun await(timeoutMillis: Long = 5_000, condition: () -> Boolean) {
    val end = System.currentTimeMillis() + timeoutMillis
    while (!condition()) {
        check(System.currentTimeMillis() < end) { "Timed out waiting for the condition." }
        shadowOf(Looper.getMainLooper()).idleFor(Duration.ofMillis(20))
        Thread.sleep(20)
    }
}

/** Lets [millis] pass, so something that should not happen has had its chance. */
fun settle(millis: Long = 300) {
    val end = System.currentTimeMillis() + millis
    await(timeoutMillis = millis + 5_000) { System.currentTimeMillis() >= end }
}
