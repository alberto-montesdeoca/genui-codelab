package com.verygoodventures.genui.agentapi

import kotlinx.coroutines.flow.toList
import kotlinx.coroutines.test.runTest
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.put
import mockwebserver3.RecordedRequest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test

class AgentClientTest {
    @get:Rule
    val mock = MockServerRule()

    private fun RecordedRequest.json() = Json.parseToJsonElement(body?.utf8().orEmpty())

    @Test
    fun `creates a session of an agent`() = runTest {
        mock.answerAlways(response(201, """{"sessionId":"abc"}"""))

        assertEquals("abc", mock.client().createSession("travel"))

        val request = mock.server.takeRequest()
        assertEquals("POST", request.method)
        assertEquals("/v1/sessions", request.url.encodedPath)
        assertEquals(buildJsonObject { put("agentId", "travel") }, request.json())
    }

    @Test
    fun `asks for a protocol only when it is given`() = runTest {
        mock.answerAlways(response(201, """{"sessionId":"abc"}"""))

        mock.client().createSession("chat", protocol = "0.9")

        assertEquals(
            buildJsonObject {
                put("agentId", "chat")
                put("protocol", "0.9")
            },
            mock.server.takeRequest().json()
        )
    }

    @Test
    fun `reports the server error when it cannot create a session`() = runTest {
        mock.answerAlways(response(400, """{"error":"Unknown agent"}"""))

        val failure = assertFailsWith<AgentApiException> { mock.client().createSession("nope") }

        assertEquals(400, failure.status)
        assertEquals("Unknown agent", failure.error)
    }

    @Test
    fun `rejects a created session without an id`() = runTest {
        for (body in listOf("{}", """{"sessionId":7}""", "[]", "not json")) {
            mock.answerAlways(response(201, body))
            val failure = assertFailsWith<AgentApiException> { mock.client().createSession("chat") }
            assertEquals(201, failure.status)
            assertTrue(failure.error, failure.error.startsWith("No \"sessionId\" in "))
        }
    }

    @Test
    fun `streams the events of a message`() = runTest {
        mock.answerAlways(response(200, ndjson(AgentEvent.Text("hi"), AgentEvent.Done)))

        val events = mock.client().sendMessage("abc", "hello").toList()

        assertEquals(listOf(AgentEvent.Text("hi"), AgentEvent.Done), events)
        val request = mock.server.takeRequest()
        assertEquals("POST /v1/sessions/abc/messages HTTP/1.1", request.requestLine)
        assertEquals(buildJsonObject { put("text", "hello") }, request.json())
    }

    @Test
    fun `sends an action as it is`() = runTest {
        mock.answerAlways(response(200, ndjson(AgentEvent.Done)))
        val action = Json.parseToJsonElement("""{"version":"1.0","action":{"name":"book"}}""") as JsonObject

        mock.client().sendAction("abc", action).toList()

        val request = mock.server.takeRequest()
        assertEquals("/v1/sessions/abc/actions", request.url.encodedPath)
        assertEquals(action, request.json())
    }

    @Test
    fun `says the session is gone on a 404`() = runTest {
        mock.answerAlways(response(404))
        assertFailsWith<SessionNotFoundException> { mock.client().sendMessage("abc", "hi").toList() }
    }

    @Test
    fun `reports an error status while streaming starts`() = runTest {
        mock.answerAlways(response(409, """{"error":"The session is still answering."}"""))

        val failure = assertFailsWith<AgentApiException> { mock.client().sendMessage("abc", "hi").toList() }

        assertEquals(409, failure.status)
        assertTrue(failure.error.contains("still"))
    }

    @Test
    fun `uses the body as the message when it is not JSON`() = runTest {
        mock.answerAlways(response(502, "Bad gateway"))
        assertEquals(
            "Bad gateway",
            assertFailsWith<AgentApiException> {
                mock.client().sendMessage("a", "b").toList()
            }.error
        )
    }

    @Test
    fun `uses the body as the message when the JSON has no error text`() = runTest {
        mock.answerAlways(response(500, """{"error":42}"""))
        assertEquals("""{"error":42}""", assertFailsWith<AgentApiException> { mock.client().resetSession("a") }.error)
    }

    @Test
    fun `resets and deletes a session`() = runTest {
        mock.answerAlways(response(204))
        val client = mock.client()

        client.resetSession("abc")
        client.deleteSession("abc")

        assertEquals(
            listOf("POST /v1/sessions/abc/reset", "DELETE /v1/sessions/abc"),
            List(2) { mock.server.takeRequest().let { "${it.method} ${it.url.encodedPath}" } }
        )
    }

    @Test
    fun `says the session is gone when resetting or deleting`() = runTest {
        mock.answerAlways(response(404))
        val client = mock.client()

        assertFailsWith<SessionNotFoundException> { client.resetSession("abc") }
        assertFailsWith<SessionNotFoundException> { client.deleteSession("abc") }
    }

    @Test
    fun `reports an unexpected status when resetting`() = runTest {
        mock.answerAlways(response(409, """{"error":"busy"}"""))
        val failure = assertFailsWith<AgentApiException> { mock.client().resetSession("abc") }
        assertEquals(409, failure.status)
        assertEquals("busy", failure.error)
    }

    @Test
    fun `reports a status other than 204 as an error even when it succeeds`() = runTest {
        mock.answerAlways(response(200))
        assertEquals(200, assertFailsWith<AgentApiException> { mock.client().deleteSession("abc") }.status)
    }

    @Test
    fun `describes its exceptions`() {
        assertEquals("AgentApiException(409): busy", AgentApiException(409, "busy").message)
        assertEquals("SessionNotFoundException(abc)", SessionNotFoundException("abc").message)
    }

    @Test
    fun `keeps the path of the base url`() = runTest {
        mock.answerAlways(response(201, """{"sessionId":"abc"}"""))

        mock.client(prefix = "/api").createSession("chat")

        assertEquals("/api/v1/sessions", mock.server.takeRequest().url.encodedPath)
    }

    @Test
    fun `escapes the session id in the path`() = runTest {
        mock.answerAlways(response(204))

        mock.client().deleteSession("a b/c")

        assertEquals("/v1/sessions/a%20b%2Fc", mock.server.takeRequest().url.encodedPath)
    }

    @Test
    fun `says the session is gone when an action finds none`() = runTest {
        mock.answerAlways(response(404))
        assertFailsWith<SessionNotFoundException> { mock.client().sendAction("abc", JsonObject(emptyMap())).toList() }
    }

    @Test
    fun `sends json`() = runTest {
        mock.answerAlways(response(200, ndjson(AgentEvent.Done)))

        mock.client().sendMessage("abc", "hi").toList()

        assertTrue(mock.server.takeRequest().headers["content-type"].orEmpty().contains("json"))
    }
}
