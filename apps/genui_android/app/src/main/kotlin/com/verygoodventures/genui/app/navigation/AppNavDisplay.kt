package com.verygoodventures.genui.app.navigation

import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.hilt.lifecycle.viewmodel.compose.hiltViewModel
import androidx.lifecycle.viewmodel.navigation3.rememberViewModelStoreNavEntryDecorator
import androidx.navigation3.runtime.NavKey
import androidx.navigation3.runtime.entryProvider
import androidx.navigation3.runtime.rememberNavBackStack
import androidx.navigation3.runtime.rememberSaveableStateHolderNavEntryDecorator
import androidx.navigation3.ui.NavDisplay
import com.verygoodventures.genui.app.a2ui.UrlOpener
import com.verygoodventures.genui.app.canvas.CanvasScreen
import com.verygoodventures.genui.app.chat.ChatKind
import com.verygoodventures.genui.app.chat.ChatScreen
import com.verygoodventures.genui.app.chat.ChatViewModel
import com.verygoodventures.genui.app.demoselector.DemoSelectorScreen
import com.verygoodventures.genui.app.hello.HelloA2uiScreen
import com.verygoodventures.genui.app.travel.TravelBookingScreen

@Composable
fun AppNavDisplay(urlOpener: UrlOpener, modifier: Modifier = Modifier) {
    val backStack = rememberNavBackStack(DemoSelector)
    val back: () -> Unit = { backStack.removeLastOrNull() }
    NavDisplay(
        backStack = backStack,
        modifier = modifier,
        onBack = back,
        entryDecorators = listOf(
            rememberSaveableStateHolderNavEntryDecorator(),
            rememberViewModelStoreNavEntryDecorator()
        ),
        entryProvider = entryProvider {
            entry<DemoSelector> { DemoSelectorScreen(onOpen = { key: NavKey -> backStack.add(key) }) }
            entry<HelloA2ui> { HelloA2uiScreen(urlOpener, onBack = back) }
            entry<Canvas> { CanvasScreen(hiltViewModel(), onBack = back) }
            entry<Chat> {
                val viewModel = hiltViewModel<ChatViewModel, ChatViewModel.Factory>(
                    creationCallback = { it.create(ChatKind.CHAT) }
                )
                ChatScreen(viewModel, onBack = back)
            }
            entry<TravelBooking> { TravelBookingScreen(onBack = back) }
        }
    )
}
