package com.verygoodventures.genui.app.canvas

import androidx.a2ui.model.processor.A2uiSurfaceModel
import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import com.verygoodventures.genui.agentapi.AgentEvent
import com.verygoodventures.genui.agentapi.UI_GENERATOR_AGENT_ID
import com.verygoodventures.genui.app.AgentSessionFactory
import com.verygoodventures.genui.app.a2ui.A2uiBridge
import com.verygoodventures.genui.app.a2ui.UrlOpener
import com.verygoodventures.genui.app.a2ui.basicCatalog
import com.verygoodventures.genui.app.di.ApplicationScope
import com.verygoodventures.genui.app.ui.AgentFailure
import com.verygoodventures.genui.app.ui.toFailure
import dagger.hilt.android.lifecycle.HiltViewModel
import javax.inject.Inject
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.Job
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.flatMapLatest
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.flow.takeWhile
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch
import kotlinx.coroutines.withTimeoutOrNull

data class CanvasState(
    val prompt: String = "",
    val showingResult: Boolean = false,
    /** The answer has ended, so an empty canvas means the answer held no UI. */
    val done: Boolean = false,
    val error: AgentFailure? = null
)

// A2UI messages are applied on another thread, so a surface can land a moment after `done`.
private const val NO_UI_GRACE_MILLIS = 500L

@HiltViewModel
class CanvasViewModel @Inject constructor(
    sessions: AgentSessionFactory,
    private val urlOpener: UrlOpener,
    @ApplicationScope private val applicationScope: CoroutineScope
) : ViewModel() {
    private val session = sessions.create(UI_GENERATOR_AGENT_ID)
    private val _state = MutableStateFlow(CanvasState())

    // Bumped on Back and on close, so an answer still streaming stops painting.
    @Volatile
    private var turn = 0
    private var pendingReset: Job? = null
    private val bridge = MutableStateFlow(newBridge())

    val state: StateFlow<CanvasState> = _state.asStateFlow()

    @OptIn(ExperimentalCoroutinesApi::class)
    val surfaces: StateFlow<List<A2uiSurfaceModel>> = bridge
        .flatMapLatest { it.surfaces }
        .stateIn(viewModelScope, SharingStarted.Eagerly, emptyList())

    fun onPromptChange(prompt: String) = _state.update { it.copy(prompt = prompt) }

    fun send() {
        val prompt = _state.value.prompt.trim()
        if (prompt.isEmpty()) return
        _state.update { it.copy(showingResult = true, done = false, error = null) }
        val current = turn
        val reset = pendingReset
        viewModelScope.launch {
            try {
                reset?.join()
                session.send(prompt).takeWhile { current == turn }.collect { apply(it, current) }
                // A stream that ends without `done` still ends the answer.
                if (current == turn) finish(current)
            } catch (e: CancellationException) {
                throw e
            } catch (e: Exception) {
                if (current == turn) _state.update { it.copy(error = e.toFailure(), done = true) }
            }
        }
    }

    /** Clears the generated UI so the next prompt starts from scratch; the prompt text stays. */
    fun back() {
        turn++
        bridge.value.close()
        bridge.value = newBridge()
        pendingReset = viewModelScope.launch { session.reset() }
        _state.update { it.copy(showingResult = false, done = false, error = null) }
    }

    override fun onCleared() {
        turn++
        bridge.value.close()
        // The ViewModel scope is gone by now; the DELETE must still reach the server.
        applicationScope.launch { session.close() }
    }

    private fun newBridge() = A2uiBridge(
        catalogs = listOf(basicCatalog(urlOpener)),
        // The canvas has no turns to continue, so what a surface sends back goes nowhere.
        onAction = {},
        onError = { error -> report(AgentFailure.Reported(error.code, error.message), turn) }
    )

    private fun apply(event: AgentEvent, current: Int) {
        when (event) {
            is AgentEvent.A2ui -> bridge.value.process(event.message)

            is AgentEvent.Error -> {
                // The events that were valid before the failure still draw.
                event.partial.forEach { apply(it, current) }
                report(AgentFailure.Reported(event.code, event.message), current)
            }

            AgentEvent.Done -> finish(current)

            // The canvas never retries, so the server sends no reset.
            is AgentEvent.Text, AgentEvent.Reset -> Unit
        }
    }

    private fun report(failure: AgentFailure, current: Int) {
        if (current == turn) _state.update { it.copy(error = failure) }
    }

    private fun finish(current: Int) {
        viewModelScope.launch {
            if (surfaces.value.isEmpty()) withTimeoutOrNull(NO_UI_GRACE_MILLIS) { surfaces.first { it.isNotEmpty() } }
            if (current == turn) _state.update { it.copy(done = true) }
        }
    }
}
