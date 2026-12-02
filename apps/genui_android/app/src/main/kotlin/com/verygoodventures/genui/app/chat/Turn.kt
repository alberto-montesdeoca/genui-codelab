package com.verygoodventures.genui.app.chat

import androidx.a2ui.model.processor.A2uiSurfaceModel
import androidx.annotation.StringRes
import com.verygoodventures.genui.agentapi.CHAT_AGENT_ID
import com.verygoodventures.genui.agentapi.TRAVEL_AGENT_ID
import com.verygoodventures.genui.app.R
import com.verygoodventures.genui.app.ui.AgentFailure
import kotlinx.coroutines.flow.StateFlow

/** The two chats of the app: they differ in agent, catalog, title and hint. */
enum class ChatKind(val agentId: String, @StringRes val title: Int, @StringRes val hint: Int) {
    CHAT(CHAT_AGENT_ID, R.string.demo_chat_title, R.string.chat_hint),
    TRAVEL(TRAVEL_AGENT_ID, R.string.demo_travel_title, R.string.travel_hint)
}

/** A piece of an answer, in the order the agent wrote it. */
sealed interface ChatPart {
    data class Text(val text: String) : ChatPart

    /** A surface the agent created; its model arrives through [ChatTurn.surfaces]. */
    data class Surface(val id: String) : ChatPart
}

/**
 * One exchange: the user's prompt and the agent's answer. Each turn has its own renderer, so a surface id never
 * clashes with one from an earlier turn.
 */
data class ChatTurn(
    val id: Int,
    val prompt: String,
    /** An action the app sent on the user's behalf: it gets no bubble. */
    val hidden: Boolean,
    val surfaces: StateFlow<List<A2uiSurfaceModel>>,
    val parts: List<ChatPart> = emptyList(),
    val retries: Int = 0,
    val error: AgentFailure? = null
)

data class ChatState(val turns: List<ChatTurn> = emptyList(), val generating: Boolean = false, val prompt: String = "")
