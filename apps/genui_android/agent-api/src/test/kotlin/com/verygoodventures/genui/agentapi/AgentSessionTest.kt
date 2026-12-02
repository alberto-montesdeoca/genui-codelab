package com.verygoodventures.genui.agentapi

import java.util.Collections
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.flow.toList
import kotlinx.coroutines.launch
import kotlinx.coroutines.test.runTest
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.put
import mockwebserver3.MockResponse
import mockwebserver3.RecordedRequest
import org.junit.Assert.assertEquals
import org.junit.Before
import org.junit.Rule
import org.junit.Test

class AgentSessionTest {
    @get:Rule
    val mock = MockServerRule()

    private val calls = Collections.synchronizedList(mutableListOf<String>())
    private val knownSessions = Collections.synchronizedSet(mutableSetOf<String>())
    private var created = 0
    private var resetStatus = 204
    private lateinit var session: AgentSession

    // The server of the Dart tests: it knows the sessions it created.
    private fun fakeServer(request: RecordedRequest): MockResponse {
        val path = request.url.encodedPath
        calls += "${request.method} $path"
        if (path == "/v1/sessions") {
            val id = "s${++created}"
            knownSessions += id
            return response(201, """{"sessionId":"$id"}""")
        }
        val id = path.split('/')[3]
        return when {
            id !in knownSessions -> response(404)
            path.endsWith("/messages") || path.endsWith("/actions") -> response(200, ndjson(AgentEvent.Done))
            path.endsWith("/reset") && resetStatus != 204 -> response(resetStatus, """{"error":"busy"}""")
            else -> response(204)
        }
    }

    @Before
    fun setUp() {
        mock.answer(::fakeServer)
        session = AgentSession(mock.client(), CHAT_AGENT_ID, "0.9")
    }

    @Test
    fun `starts the server session with the first message only`() = runTest {
        assertEquals(emptyList<String>(), calls)

        session.send("one").toList()
        session.send("two").toList()

        assertEquals(
            listOf("POST /v1/sessions", "POST /v1/sessions/s1/messages", "POST /v1/sessions/s1/messages"),
            calls
        )
    }

    @Test
    fun `asks for a session of its agent`() = runTest {
        session.send("one").toList()

        assertEquals(
            buildJsonObject {
                put("agentId", "chat")
                put("protocol", "0.9")
            }.toString(),
            mock.server.takeRequest().body?.utf8().orEmpty()
        )
    }

    @Test
    fun `asks for its protocol on every session it creates`() = runTest {
        val createBodies = Collections.synchronizedList(mutableListOf<String>())
        mock.answer { request ->
            val path = request.url.encodedPath
            when {
                path == "/v1/sessions" -> {
                    createBodies += request.body?.utf8().orEmpty()
                    response(201, """{"sessionId":"s${createBodies.size}"}""")
                }

                // The first session is forgotten, so the retry creates another.
                path.contains("/s1/") -> response(404)

                else -> response(200, ndjson(AgentEvent.Done))
            }
        }
        val v09 = AgentSession(mock.client(), TRAVEL_AGENT_ID, "0.9")

        v09.send("hi").toList()

        val expected = buildJsonObject {
            put("agentId", "travel")
            put("protocol", "0.9")
        }.toString()
        assertEquals(listOf(expected, expected), createBodies)
    }

    @Test
    fun `sends actions to the same session`() = runTest {
        session.send("one").toList()
        session.sendAction(buildJsonObject { put("version", "1.0") }).toList()

        assertEquals("POST /v1/sessions/s1/actions", calls.last())
    }

    @Test
    fun `starts a new session when the server forgot it`() = runTest {
        session.send("one").toList()
        knownSessions.clear()

        val events = session.send("two").toList()

        assertEquals(listOf<AgentEvent>(AgentEvent.Done), events)
        assertEquals("POST /v1/sessions/s2/messages", calls.last())
        assertEquals(2, created)
    }

    @Test
    fun `does not hide errors other than a lost session`() = runTest {
        mock.answer {
            if (it.url.encodedPath ==
                "/v1/sessions"
            ) {
                response(201, """{"sessionId":"x"}""")
            } else {
                response(409)
            }
        }
        assertFailsWith<AgentApiException> { session.send("hi").toList() }
    }

    @Test
    fun `resets the server session`() = runTest {
        session.send("one").toList()

        session.reset()

        assertEquals("POST /v1/sessions/s1/reset", calls.last())
    }

    @Test
    fun `starts clean when the server refuses to reset`() = runTest {
        session.send("one").toList()
        resetStatus = 409

        session.reset()

        assertEquals("DELETE /v1/sessions/s1", calls.last())
        session.send("two").toList()
        assertEquals("POST /v1/sessions/s2/messages", calls.last())
    }

    @Test
    fun `has nothing to reset before the first message`() = runTest {
        session.reset()
        assertEquals(emptyList<String>(), calls)
    }

    @Test
    fun `forgets a session the server lost when resetting`() = runTest {
        session.send("one").toList()
        knownSessions.clear()

        session.reset()
        session.send("two").toList()

        assertEquals("POST /v1/sessions/s2/messages", calls.last())
    }

    @Test
    fun `ends the server session on close`() = runTest {
        session.send("one").toList()

        session.close()
        assertEquals("DELETE /v1/sessions/s1", calls.last())
        session.close()

        assertEquals(1, calls.count { it.startsWith("DELETE") })
    }

    @Test
    fun `closing does not fail when the server is gone`() = runTest {
        session.send("one").toList()
        knownSessions.clear()
        session.close()
    }

    @Test
    fun `closing does not fail when the server cannot be reached`() = runTest {
        session.send("one").toList()
        mock.server.close()
        session.close()
    }

    @Test
    fun `gives up when a new session is lost too`() = runTest {
        mock.answer {
            if (it.url.encodedPath ==
                "/v1/sessions"
            ) {
                response(201, """{"sessionId":"x"}""")
            } else {
                response(404)
            }
        }
        assertFailsWith<SessionNotFoundException> { session.send("hi").toList() }
    }

    @Test
    fun `closing before any message does nothing`() = runTest {
        session.close()
        assertEquals(emptyList<String>(), calls)
    }

    @Test
    fun `starts one session when two messages race`() = runTest {
        val actions = JsonObject(emptyMap())
        coroutineScope {
            launch { session.send("one").toList() }
            launch { session.sendAction(actions).toList() }
        }

        assertEquals(1, created)
    }
}
