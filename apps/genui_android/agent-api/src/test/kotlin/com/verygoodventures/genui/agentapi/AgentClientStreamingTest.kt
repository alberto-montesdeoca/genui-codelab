package com.verygoodventures.genui.agentapi

import java.io.IOException
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.toList
import kotlinx.coroutines.test.runTest
import mockwebserver3.MockResponse
import mockwebserver3.MockResponseBody
import okio.BufferedSink
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test

class AgentClientStreamingTest {
    @get:Rule
    val mock = MockServerRule()

    // Sends one line, waits for the test, then writes lines until the client closes the connection.
    private class OpenEndedBody(private val firstLine: String) : MockResponseBody {
        val released = CountDownLatch(1)
        val clientGone = CountDownLatch(1)

        @Volatile
        var releasedInTime = false

        override val contentLength = -1L

        override fun writeTo(sink: BufferedSink) {
            sink.writeUtf8(firstLine)
            sink.flush()
            releasedInTime = released.await(WAIT_SECONDS, TimeUnit.SECONDS)
            try {
                repeat(MAX_LINES) {
                    sink.writeUtf8(encodeNdjsonLine(AgentEvent.Text("more")))
                    sink.flush()
                    Thread.sleep(LINE_DELAY_MILLIS)
                }
            } catch (_: IOException) {
                clientGone.countDown()
            }
        }
    }

    private fun openEnded(body: OpenEndedBody) {
        mock.answerAlways(MockResponse.Builder().addHeader("Connection", "close").body(body).build())
    }

    @Test
    fun `delivers an event while the answer is still going`() = runTest {
        val body = OpenEndedBody(encodeNdjsonLine(AgentEvent.Text("first")))
        openEnded(body)

        val first = mock.client().sendMessage("abc", "hi").first()
        body.released.countDown()
        // The server notes the release before it notices the client leaving.
        body.clientGone.await(WAIT_SECONDS, TimeUnit.SECONDS)

        assertEquals(AgentEvent.Text("first"), first)
        assertTrue("The event arrived only after the server had finished", body.releasedInTime)
    }

    @Test
    fun `closes the connection when the collector stops`() = runTest {
        val body = OpenEndedBody(encodeNdjsonLine(AgentEvent.Text("first")))
        openEnded(body)

        mock.client().sendMessage("abc", "hi").first()
        body.released.countDown()

        assertTrue("The server never saw the connection close", body.clientGone.await(WAIT_SECONDS, TimeUnit.SECONDS))
    }

    @Test
    fun `reads a multi-byte character that arrives one byte at a time`() = runTest {
        val text = "café € 😀"
        val body = ndjson(AgentEvent.Text(text), AgentEvent.Done)
        mock.answerAlways(MockResponse.Builder().chunkedBody(body, 1).build())

        val events = mock.client().sendMessage("abc", "hi").toList()

        assertEquals(listOf(AgentEvent.Text(text), AgentEvent.Done), events)
    }

    @Test
    fun `fails the stream on a line that is not a known event`() = runTest {
        mock.answerAlways(response(200, ndjson(AgentEvent.Text("ok")) + "{\"type\":\"nope\"}\n"))
        val client = mock.client()

        val received = mutableListOf<AgentEvent>()
        assertFailsWith<kotlinx.serialization.SerializationException> {
            client.sendMessage("abc", "hi").collect { received += it }
        }

        assertEquals(listOf<AgentEvent>(AgentEvent.Text("ok")), received)
    }

    private companion object {
        const val WAIT_SECONDS = 10L
        const val MAX_LINES = 500
        const val LINE_DELAY_MILLIS = 20L
    }
}
