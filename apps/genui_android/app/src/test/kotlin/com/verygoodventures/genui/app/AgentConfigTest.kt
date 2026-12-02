package com.verygoodventures.genui.app

import org.junit.Assert.assertThrows
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class AgentConfigTest {
    @Test
    fun `refuses a plain http url unless it is allowed`() {
        assertThrows(IllegalStateException::class.java) { agentClientFor("http://api.example.com") }
        agentClientFor("http://localhost:8080", allowInsecure = true)
        agentClientFor("https://api.example.com")
    }

    @Test
    fun `refuses a build without the server url`() {
        assertThrows(IllegalStateException::class.java) { agentClientFor("") }
        assertThrows(IllegalStateException::class.java) { agentClientFor("", allowInsecure = true) }
    }
}
