package com.verygoodventures.genui.travel

/**
 * Remembers which confirmations already threw confetti, so a card that scrolls out of the chat and back, or
 * survives a rotation, does not throw it again. The chat view model implements it.
 */
fun interface ConfettiTracker {
    /** Returns true the first time it sees [instance], the component scope of one confirmation. */
    fun firstShow(instance: Any): Boolean
}
