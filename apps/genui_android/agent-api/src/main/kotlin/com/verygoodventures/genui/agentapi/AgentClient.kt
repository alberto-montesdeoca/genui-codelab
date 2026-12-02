package com.verygoodventures.genui.agentapi

import io.ktor.client.HttpClient
import io.ktor.client.engine.okhttp.OkHttp
import io.ktor.client.plugins.HttpTimeout
import io.ktor.client.plugins.HttpTimeoutConfig
import io.ktor.client.plugins.timeout
import io.ktor.client.request.delete
import io.ktor.client.request.post
import io.ktor.client.request.preparePost
import io.ktor.client.request.setBody
import io.ktor.client.statement.HttpResponse
import io.ktor.client.statement.bodyAsChannel
import io.ktor.client.statement.bodyAsText
import io.ktor.http.ContentType
import io.ktor.http.HttpStatusCode
import io.ktor.http.contentType
import io.ktor.http.encodeURLPathPart
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.emitAll
import kotlinx.coroutines.flow.flow
import kotlinx.serialization.SerializationException
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.put

private const val CONNECT_TIMEOUT_MILLIS = 10_000L
private const val SOCKET_TIMEOUT_MILLIS = 60_000L

/** Talks to the backend's `/v1/sessions` routes. */
class AgentClient(baseUrl: String, private val http: HttpClient = createHttpClient()) {
    // Keeps the path of the base url, for a server behind a prefix like `/api`.
    private val baseUrl = baseUrl.trimEnd('/')

    /** [protocol] is the A2UI version the session speaks, `"0.9"` or `"1.0"`; without it the server uses `"1.0"`. */
    suspend fun createSession(agentId: String, protocol: String? = null): String {
        val response = http.post("$baseUrl/v1/sessions") {
            contentType(ContentType.Application.Json)
            setBody(
                buildJsonObject {
                    put("agentId", agentId)
                    protocol?.let { put("protocol", it) }
                }.toString()
            )
        }
        val text = response.bodyAsText()
        if (response.status != HttpStatusCode.Created) {
            throw AgentApiException(response.status.value, errorOf(text))
        }
        val id = parseObject(text)?.stringOrNull("sessionId")
        return id ?: throw AgentApiException(response.status.value, "No \"sessionId\" in $text")
    }

    /** Throws [SessionNotFoundException] on a 404. */
    fun sendMessage(sessionId: String, text: String): Flow<AgentEvent> =
        stream(sessionId, "messages", buildJsonObject { put("text", text) })

    /** [action] is an A2UI `ActionMessage` as JSON. Throws [SessionNotFoundException] on a 404. */
    fun sendAction(sessionId: String, action: JsonObject): Flow<AgentEvent> = stream(sessionId, "actions", action)

    suspend fun resetSession(sessionId: String) {
        expectNoContent(http.post(sessionUrl(sessionId, "reset")), sessionId)
    }

    suspend fun deleteSession(sessionId: String) {
        expectNoContent(http.delete(sessionUrl(sessionId)), sessionId)
    }

    // No socket timeout: the model can stay silent for longer than the limit of the short calls.
    private fun stream(sessionId: String, route: String, body: JsonObject): Flow<AgentEvent> = flow {
        http.preparePost(sessionUrl(sessionId, route)) {
            timeout { socketTimeoutMillis = HttpTimeoutConfig.INFINITE_TIMEOUT_MS }
            contentType(ContentType.Application.Json)
            setBody(body.toString())
        }.execute { response ->
            when (response.status) {
                HttpStatusCode.OK -> emitAll(decodeNdjson(response.bodyAsChannel()))
                HttpStatusCode.NotFound -> throw SessionNotFoundException(sessionId)
                else -> throw AgentApiException(response.status.value, errorOf(response.bodyAsText()))
            }
        }
    }

    private suspend fun expectNoContent(response: HttpResponse, sessionId: String) {
        when (response.status) {
            HttpStatusCode.NoContent -> return
            HttpStatusCode.NotFound -> throw SessionNotFoundException(sessionId)
            else -> throw AgentApiException(response.status.value, errorOf(response.bodyAsText()))
        }
    }

    private fun sessionUrl(id: String, route: String? = null): String =
        "$baseUrl/v1/sessions/${id.encodeURLPathPart()}" + route?.let { "/$it" }.orEmpty()
}

internal fun createHttpClient(): HttpClient = HttpClient(OkHttp) {
    install(HttpTimeout) {
        connectTimeoutMillis = CONNECT_TIMEOUT_MILLIS
        socketTimeoutMillis = SOCKET_TIMEOUT_MILLIS
    }
}

private fun parseObject(text: String): JsonObject? = try {
    Json.parseToJsonElement(text) as? JsonObject
} catch (_: SerializationException) {
    null
}

/** The server's `{"error": "..."}`, or the body as it is. */
private fun errorOf(body: String): String = parseObject(body)?.stringOrNull("error") ?: body
