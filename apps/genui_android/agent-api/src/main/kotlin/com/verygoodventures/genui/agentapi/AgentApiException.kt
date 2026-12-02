package com.verygoodventures.genui.agentapi

/** The server answered with an unexpected [status]; [error] is its `{"error"}` text or the raw body. */
class AgentApiException(val status: Int, val error: String) : Exception("AgentApiException($status): $error")

/** The server forgot the session, for example after a restart. */
class SessionNotFoundException(val sessionId: String) : Exception("SessionNotFoundException($sessionId)")
