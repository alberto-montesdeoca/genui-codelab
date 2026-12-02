package com.verygoodventures.genui.agentapi

import mockwebserver3.Dispatcher
import mockwebserver3.MockResponse
import mockwebserver3.MockWebServer
import mockwebserver3.RecordedRequest
import org.junit.rules.ExternalResource

class MockServerRule : ExternalResource() {
    val server = MockWebServer()

    /** The base url of [server], with an optional path [prefix] like `/api`. */
    fun url(prefix: String = ""): String = server.url("$prefix/").toString()

    fun client(prefix: String = "") = AgentClient(url(prefix))

    /** Answers every request with what [handler] returns. */
    fun answer(handler: (RecordedRequest) -> MockResponse) {
        server.dispatcher = object : Dispatcher() {
            override fun dispatch(request: RecordedRequest) = handler(request)
        }
    }

    /** Answers every request with [response]. */
    fun answerAlways(response: MockResponse) = answer { response }

    override fun before() = server.start()

    override fun after() = server.close()
}

fun response(code: Int, body: String = ""): MockResponse = MockResponse.Builder().code(code).body(body).build()

fun ndjson(vararg events: AgentEvent): String = events.joinToString("") { encodeNdjsonLine(it) }

inline fun <reified T : Throwable> assertFailsWith(block: () -> Unit): T {
    val failure = runCatching(block).exceptionOrNull()
        ?: throw AssertionError("Expected ${T::class.simpleName}, but nothing was thrown")
    return failure as? T ?: throw AssertionError("Expected ${T::class.simpleName}, but got $failure", failure)
}
