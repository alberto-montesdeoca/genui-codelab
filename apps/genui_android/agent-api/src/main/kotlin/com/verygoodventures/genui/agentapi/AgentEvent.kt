package com.verygoodventures.genui.agentapi

import kotlinx.serialization.SerializationException
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.put

/** An event of an agent's answer, streamed as one NDJSON line each. Every answer ends with [Done]. */
sealed interface AgentEvent {
    fun toJson(): JsonObject

    /** A piece of the model's prose, split anywhere. */
    data class Text(val text: String) : AgentEvent {
        override fun toJson() = buildJsonObject {
            put("type", "text")
            put("text", text)
        }
    }

    /** One A2UI message as JSON. */
    data class A2ui(val message: JsonObject) : AgentEvent {
        override fun toJson() = buildJsonObject {
            put("type", "a2ui")
            put("message", message)
        }
    }

    /** Chat only: a retry is coming, so drop the answer so far. */
    data object Reset : AgentEvent {
        override fun toJson() = buildJsonObject { put("type", "reset") }
    }

    /**
     * The answer failed. [code] is the A2UI error code or `MODEL_ERROR`; [partial] holds the valid events that were
     * ready before the failure.
     */
    data class Error(val code: String, val message: String, val partial: List<AgentEvent> = emptyList()) : AgentEvent {
        override fun toJson() = buildJsonObject {
            put("type", "error")
            put("code", code)
            put("message", message)
            put("partial", JsonArray(partial.map { it.toJson() }))
        }
    }

    /** The end of the answer, also after an [Error]. */
    data object Done : AgentEvent {
        override fun toJson() = buildJsonObject { put("type", "done") }
    }

    companion object {
        /** Throws a [SerializationException] when [json] is not a known event. */
        fun fromJson(json: JsonObject): AgentEvent = when (val type = json.stringOrNull("type")) {
            "text" -> Text(json.requireString("text"))

            "a2ui" -> A2ui(
                json["message"] as? JsonObject
                    ?: throw SerializationException("An a2ui event needs a \"message\" object.")
            )

            "reset" -> Reset

            "error" -> Error(
                code = json.requireString("code"),
                message = json.requireString("message"),
                partial = (json["partial"] as? JsonArray).orEmpty().filterIsInstance<JsonObject>().map(::fromJson)
            )

            "done" -> Done

            else -> throw SerializationException("Unknown event type: $type.")
        }
    }
}

internal fun JsonObject.stringOrNull(key: String): String? =
    (this[key] as? JsonPrimitive)?.takeIf { it.isString }?.content

private fun JsonObject.requireString(key: String): String =
    stringOrNull(key) ?: throw SerializationException("The \"$key\" of an event must be a string.")
