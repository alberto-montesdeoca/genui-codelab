package com.verygoodventures.genui.agentapi

import kotlinx.serialization.SerializationException
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.put
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class AgentEventTest {
    private val a2uiMessage = buildJsonObject {
        put("version", "v1.0")
        put("createSurface", buildJsonObject { put("surfaceId", "s1") })
    }

    private val events = listOf(
        AgentEvent.Text("Hello"),
        AgentEvent.A2ui(a2uiMessage),
        AgentEvent.Reset,
        AgentEvent.Error(code = "X", message = "boom"),
        AgentEvent.Error(
            code = "X",
            message = "boom",
            partial = listOf(AgentEvent.Text("half"), AgentEvent.A2ui(buildJsonObject { put("a", 1) }))
        ),
        AgentEvent.Done
    )

    private fun parse(json: String) = AgentEvent.fromJson(Json.parseToJsonElement(json) as JsonObject)

    @Test
    fun `round-trips every event through JSON`() {
        for (event in events) {
            val copy = AgentEvent.fromJson(Json.parseToJsonElement(event.toJson().toString()) as JsonObject)
            assertEquals(event, copy)
        }
    }

    @Test
    fun `writes the type of each event`() {
        assertEquals(
            listOf("text", "a2ui", "reset", "error", "error", "done"),
            events.map { it.toJson().getValue("type").toString().trim('"') }
        )
    }

    @Test
    fun `reads the partial results of an error`() {
        val error = AgentEvent.fromJson(events[4].toJson()) as AgentEvent.Error
        assertEquals(2, error.partial.size)
        assertTrue(error.partial.first() is AgentEvent.Text)
        assertTrue(error.partial.last() is AgentEvent.A2ui)
    }

    @Test
    fun `reads an error with no partial results`() {
        val error = parse("""{"type":"error","code":"X","message":"m"}""") as AgentEvent.Error
        assertTrue(error.partial.isEmpty())
    }

    @Test
    fun `skips partial entries that are not objects`() {
        val error = parse("""{"type":"error","code":"X","message":"m","partial":[1,{"type":"done"},"x"]}""")
        assertEquals(AgentEvent.Error("X", "m", listOf(AgentEvent.Done)), error)
    }

    @Test
    fun `rejects an unknown type`() {
        assertFailsWith<SerializationException> { parse("""{"type":"nope"}""") }
        assertFailsWith<SerializationException> { parse("""{"text":"no type"}""") }
    }

    @Test
    fun `rejects an event with a missing or mistyped field`() {
        assertFailsWith<SerializationException> { parse("""{"type":"text"}""") }
        assertFailsWith<SerializationException> { parse("""{"type":"text","text":5}""") }
        assertFailsWith<SerializationException> { parse("""{"type":"text","text":null}""") }
        assertFailsWith<SerializationException> { parse("""{"type":"a2ui","message":"x"}""") }
        assertFailsWith<SerializationException> { parse("""{"type":"a2ui"}""") }
        assertFailsWith<SerializationException> { parse("""{"type":"error","code":"X"}""") }
    }
}
