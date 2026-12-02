package com.verygoodventures.genui.app

import androidx.core.net.toUri
import com.verygoodventures.genui.agentapi.AgentClient

/**
 * Prompts and actions travel over [baseUrl], so it must be https unless [allowInsecure] is set, as in
 * development.
 */
fun agentClientFor(baseUrl: String, allowInsecure: Boolean = false): AgentClient {
    check(baseUrl.isNotEmpty()) { "Missing API_BASE_URL: pass -PapiBaseUrl=<server url>." }
    check(allowInsecure || baseUrl.toUri().scheme.equals("https", ignoreCase = true)) {
        "API_BASE_URL must be https, got $baseUrl."
    }
    return AgentClient(baseUrl)
}
