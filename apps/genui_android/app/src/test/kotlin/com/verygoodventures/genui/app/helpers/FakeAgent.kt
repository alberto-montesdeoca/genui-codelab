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
import io.ktor.utils.io.ByteChannel
import io.ktor.utils.io.writeStringUtf8
import java.util.concurrent.CopyOnWriteArrayList
import java.util.concurrent.atomic.AtomicInteger
import kotlinx.coroutines.CompletableDeferred
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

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

    private val held = ArrayDeque<Held>()

    /** Thrown by the next message or action request, as a lost connection would. */
    @Volatile
    var failure: (() -> Throwable)? = null

    /** While set, reset requests wait for it. */
    @Volatile
    var resetGate: CompletableDeferred<Unit>? = null

    val client = AgentClient("http://localhost:8080", HttpClient(MockEngine { request -> handle(request) }))

    @Volatile
    private var forgotten = false

    /** The server forgets the session: the next message or action gets a 404. */
    fun forgetSession() {
        forgotten = true
    }

    /** The next message or action streams what the test [Held.emit]s, until [Held.end]. */
    fun hold(): Held = Held(ByteChannel()).also { synchronized(held) { held.addLast(it) } }

    /** A streamed answer the test controls. */
    class Held(internal val channel: ByteChannel) {
        suspend fun emit(vararg events: AgentEvent) {
            events.forEach { channel.writeStringUtf8(encodeNdjsonLine(it)) }
            channel.flush()
        }

        suspend fun end() = channel.flushAndClose()

        /** Drops the connection mid-answer. */
        fun fail(cause: Throwable) = channel.cancel(cause)
    }

    val messages: List<Received> get() = received.filter { it.path.endsWith("/messages") }

    val actions: List<Received> get() = received.filter { it.path.endsWith("/actions") }

    private suspend fun MockRequestHandleScope.handle(request: HttpRequestData): HttpResponseData {
        val text = (request.body as? TextContent)?.text.orEmpty()
        val path = request.url.encodedPath
        received += Received(request.method, path, text.takeIf { it.isNotEmpty() }?.let(Json::parseToJsonElement))
        return when {
            path == "/v1/sessions" -> respond(
                """{"sessionId":"s${sessions.incrementAndGet()}"}""",
                HttpStatusCode.Created
            )

            path.endsWith("/messages") || path.endsWith("/actions") -> {
                failure?.let { throw it() }
                if (forgotten) {
                    forgotten = false
                    return respondError(HttpStatusCode.NotFound)
                }
                val stream = synchronized(held) { held.removeFirstOrNull() }
                if (stream != null) {
                    return respond(
                        stream.channel,
                        HttpStatusCode.OK,
                        headersOf(HttpHeaders.ContentType, "application/x-ndjson")
                    )
                }
                val events = synchronized(answers) { answers.removeFirstOrNull() }.orEmpty()
                respond(
                    events.joinToString("") { encodeNdjsonLine(it) },
                    HttpStatusCode.OK,
                    headersOf(HttpHeaders.ContentType, "application/x-ndjson")
                )
            }

            else -> {
                resetGate?.await()
                respondError(HttpStatusCode.NoContent)
            }
        }
    }
}

/** The A2UI messages of a surface with one Text (protocol v0.9), as the agent would stream them. */
fun textSurface(surfaceId: String, text: String): List<AgentEvent> = listOf(
    """{"version":"v0.9","createSurface":{"surfaceId":"$surfaceId","catalogId":"$BASIC_CATALOG_ID"}}""",
    """{"version":"v0.9","updateComponents":{"surfaceId":"$surfaceId","components":[
        {"id":"root","component":"Text","text":"$text"}]}}"""
).map { AgentEvent.A2ui(Json.parseToJsonElement(it) as JsonObject) }

private const val BASIC_CATALOG_ID = "https://a2ui.org/specification/v0_9/catalogs/basic/catalog.json"

/** A surface with one Button that sends the action [action] with `{"picked":"one"}` as context (protocol v0.9). */
fun buttonSurface(surfaceId: String, label: String, action: String): List<AgentEvent> = listOf(
    """{"version":"v0.9","createSurface":{"surfaceId":"$surfaceId","catalogId":"$BASIC_CATALOG_ID"}}""",
    """{"version":"v0.9","updateComponents":{"surfaceId":"$surfaceId","components":[
        {"id":"root","component":"Button","child":"label","variant":"primary",
         "action":{"event":{"name":"$action","context":{"picked":"one"}}}},
        {"id":"label","component":"Text","text":"$label"}]}}"""
).map { AgentEvent.A2ui(Json.parseToJsonElement(it) as JsonObject) }

/** A surface with a travel `BookingConfirmation` (catalog `travel-booking/v1`, protocol v0.9). */
fun confirmationSurface(surfaceId: String, title: String): List<AgentEvent> = listOf(
    """{"version":"v0.9","createSurface":{"surfaceId":"$surfaceId","catalogId":"travel-booking/v1"}}""",
    """{"version":"v0.9","updateComponents":{"surfaceId":"$surfaceId","components":[
        {"id":"root","component":"BookingConfirmation","title":"$title","details":["Lisbon"],"reference":"TRV-1"}]}}"""
).map { AgentEvent.A2ui(Json.parseToJsonElement(it) as JsonObject) }
