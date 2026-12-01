package com.verygoodventures.genui.agentapi

import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonObject
import org.junit.Assert.assertEquals
import org.junit.Test

class ModuleSmokeTest {
    @Test
    fun decodesJson() {
        assertEquals(JsonObject(emptyMap()), Json.parseToJsonElement("{}"))
    }
}
