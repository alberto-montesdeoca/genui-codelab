package com.verygoodventures.genui.agentapi

import io.ktor.utils.io.ByteChannel
import io.ktor.utils.io.ByteReadChannel
import io.ktor.utils.io.writeFully
import kotlinx.coroutines.flow.toList
import kotlinx.coroutines.launch
import kotlinx.coroutines.test.runTest
import kotlinx.serialization.SerializationException
import org.junit.Assert.assertEquals
import org.junit.Test

class NdjsonDecoderTest {
    @Test
    fun `writes one line per event`() {
        assertEquals("""{"type":"text","text":"hi"}""" + "\n", encodeNdjsonLine(AgentEvent.Text("hi")))
    }

    @Test
    fun `decodes events split across chunks, skipping blank lines`() = runTest {
        val bytes = (encodeNdjsonLine(AgentEvent.Text("a")) + "\n" + encodeNdjsonLine(AgentEvent.Done)).toByteArray()
        val channel = ByteChannel()
        launch {
            channel.writeFully(bytes, 0, 10)
            channel.flush()
            channel.writeFully(bytes, 10, bytes.size)
            channel.close()
        }
        assertEquals(listOf(AgentEvent.Text("a"), AgentEvent.Done), decodeNdjson(channel).toList())
    }

    @Test
    fun `keeps a multi-byte character that is split across two chunks`() = runTest {
        val bytes = encodeNdjsonLine(AgentEvent.Text("café € 😀")).toByteArray()
        // The euro sign takes three bytes: cut inside it, then inside the emoji's four.
        val euro = bytes.indexOfFirst { it == 0xE2.toByte() }
        val emoji = bytes.indexOfFirst { it == 0xF0.toByte() }
        val channel = ByteChannel()
        launch {
            var from = 0
            for (cut in listOf(euro + 1, emoji + 2, bytes.size)) {
                channel.writeFully(bytes, from, cut)
                channel.flush()
                from = cut
            }
            channel.close()
        }
        assertEquals(
            listOf<AgentEvent>(AgentEvent.Text("café € 😀")),
            decodeNdjson(channel).toList()
        )
    }

    @Test
    fun `reads the last line when it has no line break`() = runTest {
        val events = decodeNdjson(ByteReadChannel("""{"type":"done"}""".toByteArray())).toList()
        assertEquals(listOf<AgentEvent>(AgentEvent.Done), events)
    }

    @Test
    fun `reads lines that end in a carriage return`() = runTest {
        val events = decodeNdjson(ByteReadChannel("{\"type\":\"reset\"}\r\n{\"type\":\"done\"}\r\n".toByteArray()))
        assertEquals(listOf(AgentEvent.Reset, AgentEvent.Done), events.toList())
    }

    @Test
    fun `rejects a line that is not an object`() = runTest {
        assertFailsWith<SerializationException> { decodeNdjson(ByteReadChannel("[1]\n".toByteArray())).toList() }
    }

    @Test
    fun `rejects a line that is not JSON`() = runTest {
        assertFailsWith<SerializationException> { decodeNdjson(ByteReadChannel("oops\n".toByteArray())).toList() }
    }

    @Test
    fun `rejects an unknown event`() = runTest {
        assertFailsWith<SerializationException> {
            decodeNdjson(ByteReadChannel("""{"type":"nope"}""".toByteArray())).toList()
        }
    }
}
