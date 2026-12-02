package com.verygoodventures.genui.app.ui

import androidx.compose.runtime.Composable
import androidx.compose.ui.res.stringResource
import com.verygoodventures.genui.agentapi.AgentApiException
import com.verygoodventures.genui.agentapi.SessionNotFoundException
import com.verygoodventures.genui.app.R
import java.io.IOException

/** Why an answer failed, kept apart from the wording so the text is localized where it is shown. */
sealed interface AgentFailure {
    data class Api(val status: Int) : AgentFailure

    data object SessionEnded : AgentFailure

    data object Offline : AgentFailure

    data object Unknown : AgentFailure

    /** An error the agent or the renderer reported, with its A2UI [code]. */
    data class Reported(val code: String, val message: String) : AgentFailure
}

/** Never carries the exception's own text. */
fun Throwable.toFailure(): AgentFailure = when (this) {
    is AgentApiException -> AgentFailure.Api(status)
    is SessionNotFoundException -> AgentFailure.SessionEnded
    is IOException -> AgentFailure.Offline
    else -> AgentFailure.Unknown
}

@Composable
fun AgentFailure.text(): String = when (this) {
    is AgentFailure.Api -> stringResource(R.string.error_server, status)
    AgentFailure.SessionEnded -> stringResource(R.string.error_session_ended)
    AgentFailure.Offline -> stringResource(R.string.error_offline)
    AgentFailure.Unknown -> stringResource(R.string.error_unknown)
    is AgentFailure.Reported -> stringResource(R.string.error_reported, code, message)
}
