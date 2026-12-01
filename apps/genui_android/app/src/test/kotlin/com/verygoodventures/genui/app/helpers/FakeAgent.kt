package com.verygoodventures.genui.app.helpers

import com.verygoodventures.genui.agentapi.AgentClient
import com.verygoodventures.genui.agentapi.AgentEvent
import com.verygoodventures.genui.agentapi.encodeNdjsonLine
import io.ktor.client.HttpClient
import io.ktor.client.engine.mock.MockEngine
import io.ktor.client.engine.mock.MockRequestHandleScope
import io.ktor.client.engine.mock.respond
import io.ktor.client.engine.mock.respondError
import io.ktor.client.request.HttpRequestData
import io.ktor.client.request.HttpResponseData
import io.ktor.http.HttpHeaders
import io.ktor.http.HttpMethod
import io.ktor.http.HttpStatusCode
import io.ktor.http.content.TextContent
import io.ktor.http.headersOf
import java.util.concurrent.CopyOnWriteArrayList
import java.util.concurrent.atomic.AtomicInteger
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonElement

/** A request the fake server received, with its decoded JSON body. */
data class Received(val method: HttpMethod, val path: String, val body: JsonElement?)

/**
 * A fake backend on Ktor's `MockEngine`: it answers every message and action with the next of [answers], and
 * records what the app sent.
 */
class FakeAgent(answers: List<List<AgentEvent>> = emptyList()) {
    private val answers = ArrayDeque(answers)
    private val sessions = AtomicInteger()

    val received = CopyOnWriteArrayList<Received>()

    val client = AgentClient("http://localhost:8080", HttpClient(MockEngine { request -> handle(request) }))

    val messages: List<Received> get() = received.filter { it.path.endsWith("/messages") }

    val actions: List<Received> get() = received.filter { it.path.endsWith("/actions") }

    private fun MockRequestHandleScope.handle(request: HttpRequestData): HttpResponseData {
        val text = (request.body as? TextContent)?.text.orEmpty()
        val path = request.url.encodedPath
        received += Received(request.method, path, text.takeIf { it.isNotEmpty() }?.let(Json::parseToJsonElement))
        return when {
            path == "/v1/sessions" -> respond(
                """{"sessionId":"s${sessions.incrementAndGet()}"}""",
                HttpStatusCode.Created
            )

            path.endsWith("/messages") || path.endsWith("/actions") -> {
                val events = synchronized(answers) { answers.removeFirstOrNull() }.orEmpty()
                respond(
                    events.joinToString("") { encodeNdjsonLine(it) },
                    HttpStatusCode.OK,
                    headersOf(HttpHeaders.ContentType, "application/x-ndjson")
                )
            }

            else -> respondError(HttpStatusCode.NoContent)
        }
    }
}
