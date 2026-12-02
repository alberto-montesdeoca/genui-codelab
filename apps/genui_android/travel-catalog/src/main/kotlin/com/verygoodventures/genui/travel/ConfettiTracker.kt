package com.verygoodventures.genui.travel

import androidx.compose.runtime.compositionLocalOf

/**
 * Remembers which confirmations already threw confetti, so a card that scrolls out of the chat and back, or
 * survives a rotation, does not throw it again. The chat view model implements it.
 */
fun interface ConfettiTracker {
    /** Returns true the first time it sees [instance], which identifies one confirmation. */
    fun firstShow(instance: Any): Boolean
}

/**
 * Names the surface a confirmation is drawn in, for example turn and surface id. The component scope changes with every
 * composition, so a rotation would throw the confetti again; with this key the tracker recognizes the same
 * confirmation. The host must provide it.
 */
val LocalConfettiKey = compositionLocalOf<Any> { error("LocalConfettiKey is not provided") }
