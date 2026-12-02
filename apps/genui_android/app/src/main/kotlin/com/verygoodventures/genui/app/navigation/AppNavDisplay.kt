package com.verygoodventures.genui.app.navigation

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.hilt.lifecycle.viewmodel.compose.hiltViewModel
import androidx.lifecycle.viewmodel.navigation3.rememberViewModelStoreNavEntryDecorator
import androidx.navigation3.runtime.NavKey
import androidx.navigation3.runtime.entryProvider
import androidx.navigation3.runtime.rememberNavBackStack
import androidx.navigation3.runtime.rememberSaveableStateHolderNavEntryDecorator
import androidx.navigation3.ui.NavDisplay
import com.verygoodventures.genui.app.R
import com.verygoodventures.genui.app.a2ui.UrlOpener
import com.verygoodventures.genui.app.canvas.CanvasScreen
import com.verygoodventures.genui.app.demoselector.DemoSelectorScreen
import com.verygoodventures.genui.app.hello.HelloA2uiScreen
import com.verygoodventures.genui.app.ui.BackTopBar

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
            entry<Chat> { PlaceholderScreen(R.string.demo_chat_title, back) }
            entry<TravelBooking> { PlaceholderScreen(R.string.demo_travel_title, back) }
        }
    )
}

// Phases 8 and 9 replace these.
@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun PlaceholderScreen(titleRes: Int, onBack: () -> Unit) {
    Scaffold(topBar = { BackTopBar(stringResource(titleRes), onBack) }) { padding ->
        Box(Modifier.fillMaxSize().padding(padding), contentAlignment = Alignment.Center) {
            Text(stringResource(R.string.coming_soon))
        }
    }
}
