package com.verygoodventures.genui.app.a2ui

import androidx.a2ui.compose.runtime.A2uiMessageParser
import androidx.a2ui.compose.ui.A2uiCatalog
import androidx.a2ui.compose.ui.A2uiMessageProcessor
import androidx.a2ui.model.processor.A2uiSurfaceModel
import androidx.a2ui.model.processor.processInput
import androidx.a2ui.model.protocol.A2uiClientErrorMessage
import androidx.a2ui.model.protocol.A2uiClientEventMessage
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.TimeZone
import kotlinx.coroutines.CoroutineDispatcher
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.CoroutineStart
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.launch
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonNull
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.contentOrNull
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import kotlinx.serialization.json.put

private const val PROTOCOL_VERSION = "v0.9"

/**
 * Owns one `A2uiMessageProcessor`: A2UI messages go in with [process], surfaces come out of [surfaces], and what
 * the surfaces send back leaves through [onAction] (a v0.9 `action` envelope, ready for `AgentSession.sendAction`)
 * and [onError] (a message the library could not apply).
 *
 * A chat turn, or a canvas session, gets one bridge and closes it when it is over.
 */
class A2uiBridge(
    catalogs: List<A2uiCatalog>,
    private val onAction: (JsonObject) -> Unit,
    private val onError: (A2uiClientErrorMessage) -> Unit,
    dispatcher: CoroutineDispatcher = Dispatchers.Default
) {
    private val processor = A2uiMessageProcessor(catalogs = catalogs)
    private val parser = A2uiMessageParser()
    private val guard = CycleGuard()
    private val scope = CoroutineScope(SupervisorJob() + dispatcher)

    @Volatile
    private var closed = false

    val surfaces: StateFlow<List<A2uiSurfaceModel>> get() = processor.activeSurfaces

    init {
        scope.launch { processor.collectMessages() }
        scope.launch(start = CoroutineStart.UNDISPATCHED) {
            processor.outboundEvents.collect { message ->
                when (message) {
                    is A2uiClientEventMessage -> onAction(message.toActionJson())
                    is A2uiClientErrorMessage -> onError(message)
                }
            }
        }
    }

    /** Applies one A2UI message; it never throws, and does nothing once the bridge is closed. */
    fun process(message: JsonObject) {
        if (closed) return
        val cycle = guard.check(message)
        if (cycle == null) {
            processor.processInput(parser, message.toString())
        } else {
            val surfaceId = (
                (message["updateComponents"] as? JsonObject)?.get(
                    "surfaceId"
                ) as? JsonPrimitive
                )?.contentOrNull
            onError(
                A2uiClientErrorMessage(
                    code = "VALIDATION_FAILED",
                    surfaceId = surfaceId.orEmpty(),
                    message = "Cyclic reference at component \"$cycle\".",
                    context = mapOf("path" to "/components/$cycle")
                )
            )
        }
    }

    /** Stops the processor, so late events from a cancelled answer are dropped. */
    fun close() {
        closed = true
        scope.cancel()
    }
}

/** The renderer-to-agent `action` envelope of protocol v0.9. */
internal fun A2uiClientEventMessage.toActionJson(): JsonObject = buildJsonObject {
    put("version", PROTOCOL_VERSION)
    put(
        "action",
        buildJsonObject {
            put("name", type)
            put("surfaceId", surfaceId)
            put("sourceComponentId", componentId)
            put("timestamp", timestamp.toIsoUtc())
            put("context", context.toJsonElement())
        }
    )
}

// java.time needs API 26 and the app supports 24.
private fun Long.toIsoUtc(): String = SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss.SSS'Z'", Locale.US)
    .apply { timeZone = TimeZone.getTimeZone("UTC") }
    .format(Date(this))

private fun Any?.toJsonElement(): JsonElement = when (this) {
    null -> JsonNull
    is JsonElement -> this
    is String -> JsonPrimitive(this)
    is Boolean -> JsonPrimitive(this)
    is Number -> JsonPrimitive(this)
    is Map<*, *> -> JsonObject(entries.associate { (key, value) -> key.toString() to value.toJsonElement() })
    is Iterable<*> -> JsonArray(map { it.toJsonElement() })
    else -> JsonPrimitive(toString())
}
