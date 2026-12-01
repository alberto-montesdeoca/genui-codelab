package com.verygoodventures.genui.travel

import androidx.a2ui.model.protocol.A2uiProtocolConstants
import org.junit.Assert.assertEquals
import org.junit.Test

class ModuleSmokeTest {
    @Test
    fun androidSpeaksProtocolV09() {
        assertEquals("v0.9", A2uiProtocolConstants.PROTOCOL_VERSION)
    }
}
