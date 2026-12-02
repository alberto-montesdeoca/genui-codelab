package com.verygoodventures.genui.app

import com.verygoodventures.genui.agentapi.AgentClient
import com.verygoodventures.genui.agentapi.AgentSession
import javax.inject.Inject
import javax.inject.Singleton

/** The wire value of A2UI v0.9, the protocol this app renders (Flutter stays on 1.0). */
const val SESSION_PROTOCOL = "0.9"

@Singleton
class AgentSessionFactory @Inject constructor(private val client: AgentClient) {
    fun create(agentId: String) = AgentSession(client, agentId, SESSION_PROTOCOL)
}
