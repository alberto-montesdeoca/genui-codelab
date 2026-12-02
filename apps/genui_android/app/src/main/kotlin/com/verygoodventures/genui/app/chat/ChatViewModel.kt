package com.verygoodventures.genui.app.chat

import androidx.a2ui.compose.ui.A2uiCatalog
import androidx.a2ui.model.catalog.functions.A2uiUrlOpener
import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import com.verygoodventures.genui.agentapi.AgentEvent
import com.verygoodventures.genui.agentapi.AgentSession
import com.verygoodventures.genui.app.AgentSessionFactory
import com.verygoodventures.genui.app.a2ui.A2uiBridge
import com.verygoodventures.genui.app.a2ui.UrlOpener
import com.verygoodventures.genui.app.a2ui.basicCatalog
import com.verygoodventures.genui.app.di.ApplicationScope
import com.verygoodventures.genui.app.ui.AgentFailure
import com.verygoodventures.genui.app.ui.toFailure
import com.verygoodventures.genui.travel.ConfettiTracker
import com.verygoodventures.genui.travel.travelCatalog
import dagger.assisted.Assisted
import dagger.assisted.AssistedFactory
import dagger.assisted.AssistedInject
import dagger.hilt.android.lifecycle.HiltViewModel
import java.util.Collections
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive

/**
 * Shared by the chat and the travel booking. It owns the session and the stream, so a rotation, a theme or a
 * locale change keeps an answer running.
 */
@HiltViewModel(assistedFactory = ChatViewModel.Factory::class)
class ChatViewModel @AssistedInject constructor(
    @Assisted val kind: ChatKind,
    sessions: AgentSessionFactory,
    private val urlOpener: UrlOpener,
    @ApplicationScope private val applicationScope: CoroutineScope
) : ViewModel(),
    ConfettiTracker {
    @AssistedFactory
    interface Factory {
        fun create(kind: ChatKind): ChatViewModel
    }

    private val session: AgentSession = sessions.create(kind.agentId)
    private val _state = MutableStateFlow(ChatState())
    private val bridges = mutableMapOf<Int, A2uiBridge>()
    private var nextTurnId = 0

    private val celebrated: MutableSet<Any> = Collections.synchronizedSet(HashSet())

    val state: StateFlow<ChatState> = _state.asStateFlow()

    override fun firstShow(instance: Any): Boolean = celebrated.add(instance)

    fun onPromptChange(prompt: String) = _state.update { it.copy(prompt = prompt) }

    fun send() {
        val prompt = _state.value.prompt.trim()
        if (prompt.isEmpty() || _state.value.generating) return
        ask(prompt, hidden = false) { session.send(prompt) }
    }

    /** What a component sent back: a v0.9 action envelope. It is ignored while an answer is coming. */
    internal fun sendAction(action: JsonObject) {
        ask(prompt = "", hidden = true) { session.sendAction(action) }
    }

    private fun ask(prompt: String, hidden: Boolean, events: () -> Flow<AgentEvent>) {
        val id = synchronized(this) { nextTurnId++ }
        val bridge = newBridge(id)
        var started = false
        _state.update { current ->
            started = !current.generating
            if (current.generating) {
                current
            } else {
                val cleared = if (hidden) current.prompt else ""
                current.copy(
                    turns = current.turns + ChatTurn(id, prompt, hidden, bridge.surfaces),
                    generating = true,
                    prompt = cleared
                )
            }
        }
        if (!started) {
            bridge.close()
            return
        }
        synchronized(bridges) { bridges[id] = bridge }
        viewModelScope.launch {
            try {
                events().collect { apply(id, it) }
            } catch (e: CancellationException) {
                throw e
            } catch (e: Exception) {
                update(id) { it.copy(error = e.toFailure()) }
            }
            _state.update { it.copy(generating = false) }
        }
    }

    private fun newBridge(turnId: Int) = A2uiBridge(
        catalogs = listOf(catalog()),
        onAction = ::sendAction,
        onError = { error ->
            update(turnId) { it.copy(error = it.error ?: AgentFailure.Reported(error.code, error.message)) }
        }
    )

    private fun catalog(): A2uiCatalog = when (kind) {
        ChatKind.CHAT -> basicCatalog(urlOpener)
        ChatKind.TRAVEL -> travelCatalog(this, A2uiUrlOpener { urlOpener.open(it) })
    }

    private fun apply(id: Int, event: AgentEvent) {
        when (event) {
            is AgentEvent.Text -> update(id) { turn ->
                val last = turn.parts.lastOrNull()
                // The stream splits text anywhere: join it into one paragraph.
                val parts = if (last is ChatPart.Text) {
                    turn.parts.dropLast(1) + ChatPart.Text(last.text + event.text)
                } else {
                    turn.parts + ChatPart.Text(event.text)
                }
                turn.copy(parts = parts)
            }

            is AgentEvent.A2ui -> {
                synchronized(bridges) { bridges[id] }?.process(event.message)
                event.message.createdSurface()?.let { surface ->
                    update(id) { turn ->
                        if (turn.parts.any { it is ChatPart.Surface && it.id == surface }) {
                            turn
                        } else {
                            turn.copy(parts = turn.parts + ChatPart.Surface(surface))
                        }
                    }
                }
            }

            AgentEvent.Reset -> {
                // The surfaces already created go with the old renderer, so the new answer can reuse their ids.
                val fresh = newBridge(id)
                synchronized(bridges) { bridges.put(id, fresh) }?.close()
                update(id) { it.copy(parts = emptyList(), retries = it.retries + 1, surfaces = fresh.surfaces) }
            }

            is AgentEvent.Error -> {
                event.partial.forEach { apply(id, it) }
                update(id) { it.copy(error = AgentFailure.Reported(event.code, event.message)) }
            }

            AgentEvent.Done -> Unit
        }
    }

    private fun update(id: Int, change: (ChatTurn) -> ChatTurn) = _state.update { state ->
        state.copy(turns = state.turns.map { if (it.id == id) change(it) else it })
    }

    override fun onCleared() {
        synchronized(bridges) { bridges.values.forEach { it.close() } }
        // The ViewModel scope is gone by now; the DELETE must still reach the server.
        applicationScope.launch { session.close() }
    }
}

private fun JsonObject.createdSurface(): String? =
    this["createSurface"]?.jsonObject?.get("surfaceId")?.jsonPrimitive?.content
