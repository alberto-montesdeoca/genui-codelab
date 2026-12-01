package com.verygoodventures.genui.agentapi

import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.catch
import kotlinx.coroutines.flow.emitAll
import kotlinx.coroutines.flow.flow
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.serialization.json.JsonObject

/**
 * A conversation with one agent. It starts with the first message, and starts again if the server forgot it.
 * [protocol] is asked for on every session it creates; see [AgentClient.createSession].
 */
class AgentSession(private val client: AgentClient, private val agentId: String, private val protocol: String? = null) {
    private val creation = Mutex()

    @Volatile
    private var sessionId: String? = null

    fun send(text: String): Flow<AgentEvent> = withSession { id -> client.sendMessage(id, text) }

    /** [action] is an A2UI `ActionMessage` as JSON. */
    fun sendAction(action: JsonObject): Flow<AgentEvent> = withSession { id -> client.sendAction(id, action) }

    suspend fun reset() {
        val id = sessionId ?: return
        try {
            client.resetSession(id)
        } catch (e: Exception) {
            // Maybe still answering: a new session starts clean anyway.
            currentCoroutineContext().ensureActive()
            close()
        }
    }

    /** Ends the server session, if there is one. */
    suspend fun close() {
        val id = sessionId ?: return
        sessionId = null
        try {
            client.deleteSession(id)
        } catch (e: Exception) {
            // The server drops old sessions anyway.
            currentCoroutineContext().ensureActive()
        }
    }

    private suspend fun ensure(): String = creation.withLock {
        sessionId ?: client.createSession(agentId, protocol).also { sessionId = it }
    }

    private fun withSession(call: (String) -> Flow<AgentEvent>): Flow<AgentEvent> = flow { emitAll(call(ensure())) }
        .catch { error ->
            if (error !is SessionNotFoundException) throw error
            // The history went with the old session.
            sessionId = null
            emitAll(call(ensure()))
        }
}
