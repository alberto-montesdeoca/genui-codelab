package com.verygoodventures.genui.app.travel

import androidx.compose.runtime.Composable
import androidx.hilt.lifecycle.viewmodel.compose.hiltViewModel
import com.verygoodventures.genui.app.chat.ChatKind
import com.verygoodventures.genui.app.chat.ChatScreen
import com.verygoodventures.genui.app.chat.ChatViewModel

/** The chat with the `travel` agent and the travel catalog: title "Travel booking", hint "Where do you want to go?". */
@Composable
fun TravelBookingScreen(
    onBack: () -> Unit,
    viewModel: ChatViewModel = hiltViewModel<ChatViewModel, ChatViewModel.Factory>(
        creationCallback = { it.create(ChatKind.TRAVEL) }
    )
) {
    ChatScreen(viewModel, onBack)
}
