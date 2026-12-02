package com.verygoodventures.genui.app.ui

import androidx.compose.material3.Text
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.test.junit4.v2.createComposeRule
import androidx.compose.ui.test.onNodeWithText
import com.verygoodventures.genui.agentapi.AgentApiException
import com.verygoodventures.genui.agentapi.SessionNotFoundException
import java.io.IOException
import org.junit.Assert.assertEquals
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class AgentErrorTextTest {
    @get:Rule
    val compose = createComposeRule()

    @Test
    fun `maps what went wrong`() {
        assertEquals(AgentFailure.Api(500), AgentApiException(500, "boom").toFailure())
        assertEquals(AgentFailure.SessionEnded, SessionNotFoundException("s1").toFailure())
        assertEquals(AgentFailure.Offline, IOException("no route").toFailure())
        assertEquals(AgentFailure.Unknown, IllegalStateException("secret detail").toFailure())
    }

    @Test
    fun `shows localized text, never the exception text`() {
        val cases = mapOf(
            AgentFailure.Api(500) to "The server answered with an error (500)",
            AgentFailure.SessionEnded to "This session ended",
            AgentFailure.Offline to "Can't reach the server",
            AgentFailure.Unknown to "Something went wrong",
            AgentFailure.Reported("MODEL_ERROR", "Quota") to "MODEL_ERROR: Quota"
        )
        var failure: AgentFailure by mutableStateOf<AgentFailure>(AgentFailure.Unknown)
        compose.setContent { Text(failure.text()) }

        cases.forEach { (case, text) ->
            compose.runOnUiThread { failure = case }
            compose.onNodeWithText(text).assertExists()
        }
    }
}
