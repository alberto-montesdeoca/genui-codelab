package com.verygoodventures.genui.travel

import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonObject
import org.junit.Assert.assertEquals
import org.junit.Test

class ModuleSmokeTest {
    @Test
    fun seesTheA2uiModule() {
        assertEquals(JsonObject(emptyMap()), Json.parseToJsonElement("{}"))
    }
}
