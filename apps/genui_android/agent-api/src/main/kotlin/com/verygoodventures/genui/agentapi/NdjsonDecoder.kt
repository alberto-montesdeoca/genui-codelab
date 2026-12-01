package com.verygoodventures.genui.agentapi

import io.ktor.utils.io.ByteReadChannel
import io.ktor.utils.io.readLine
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.flow
import kotlinx.serialization.SerializationException
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonObject

fun encodeNdjsonLine(event: AgentEvent): String = "${event.toJson()}\n"

/**
 * Reads events as each line arrives, skipping blank lines. Throws a [SerializationException] on a line that is not
 * a known event.
 */
fun decodeNdjson(channel: ByteReadChannel): Flow<AgentEvent> = flow {
    while (true) {
        val line = channel.readLine() ?: break
        if (line.isBlank()) continue
        val json = Json.parseToJsonElement(line) as? JsonObject
            ?: throw SerializationException("An NDJSON line must be an object: $line")
        emit(AgentEvent.fromJson(json))
    }
}
