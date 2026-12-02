package com.verygoodventures.genui.app.chat

import androidx.compose.foundation.gestures.scrollBy
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.consumeWindowInsets
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.Send
import androidx.compose.material.icons.filled.KeyboardArrowDown
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.ExtendedFloatingActionButton
import androidx.compose.material3.FilledIconButton
import androidx.compose.material3.Icon
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.a2ui.A2uiSurface
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshotFlow
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.res.pluralStringResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.dp
import com.verygoodventures.genui.app.R
import com.verygoodventures.genui.app.ui.BackTopBar
import com.verygoodventures.genui.app.ui.ReadableWidth
import com.verygoodventures.genui.app.ui.text
import com.verygoodventures.genui.travel.LocalConfettiKey
import kotlinx.coroutines.flow.filter
import kotlinx.coroutines.launch

private const val DISABLED_ALPHA = 0.6f
private const val TO_THE_END = 1_000_000f

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ChatScreen(viewModel: ChatViewModel, onBack: () -> Unit) {
    val state by viewModel.state.collectAsState()
    val listState = rememberLazyListState()
    val follow = rememberFollowLatest(listState, state)
    val scope = rememberCoroutineScope()

    Scaffold(topBar = { BackTopBar(stringResource(viewModel.kind.title), onBack) }) { padding ->
        ReadableWidth(Modifier.padding(padding).consumeWindowInsets(padding).imePadding()) {
            Column {
                Box(Modifier.weight(1f)) {
                    LazyColumn(
                        state = listState,
                        contentPadding = PaddingValues(16.dp),
                        verticalArrangement = Arrangement.spacedBy(16.dp)
                    ) {
                        items(state.turns, key = { it.id }) { TurnView(it, state.generating) }
                        if (state.generating) item { LinearProgressIndicator(Modifier.fillMaxWidth().padding(8.dp)) }
                    }
                    if (!follow.value) {
                        ExtendedFloatingActionButton(
                            onClick = {
                                follow.value = true
                                scope.launch { listState.scrollToEnd() }
                            },
                            modifier = Modifier.align(Alignment.BottomCenter).padding(16.dp)
                        ) {
                            Icon(Icons.Default.KeyboardArrowDown, contentDescription = null)
                            Spacer(Modifier.width(8.dp))
                            Text(stringResource(R.string.jump_to_latest))
                        }
                    }
                }
                InputBar(
                    state.prompt,
                    stringResource(viewModel.kind.hint),
                    state.generating,
                    viewModel::onPromptChange,
                    viewModel::send
                )
            }
        }
    }
}

/**
 * Follows new content only while the list is at the bottom: the user scrolling away stops it, scrolling back to the
 * end resumes it. Returns whether it is following.
 */
@Composable
private fun rememberFollowLatest(listState: LazyListState, state: ChatState): FollowState {
    val follow = remember { FollowState() }
    LaunchedEffect(listState) {
        snapshotFlow { listState.isScrollInProgress to !listState.canScrollForward }
            .filter { (scrolling, _) -> !scrolling }
            .collect { (_, atEnd) -> follow.value = atEnd }
    }
    val signature = state.turns.sumOf { turn ->
        turn.parts.sumOf { part -> if (part is ChatPart.Text) part.text.length + 1 else 1 } + 1
    } + if (state.generating) 1 else 0
    LaunchedEffect(signature) {
        if (follow.value && listState.layoutInfo.totalItemsCount > 0) listState.scrollToEnd()
    }
    return follow
}

private class FollowState {
    var value by mutableStateOf(true)
}

private suspend fun LazyListState.scrollToEnd() {
    animateScrollToItem(layoutInfo.totalItemsCount - 1)
    scrollBy(TO_THE_END)
}

@Composable
private fun InputBar(
    prompt: String,
    hint: String,
    generating: Boolean,
    onChange: (String) -> Unit,
    onSend: () -> Unit
) {
    Row(Modifier.padding(16.dp), verticalAlignment = Alignment.Bottom) {
        OutlinedTextField(
            value = prompt,
            onValueChange = onChange,
            modifier = Modifier.weight(1f),
            placeholder = { Text(hint) },
            maxLines = 5
        )
        Spacer(Modifier.width(8.dp))
        FilledIconButton(onClick = onSend, enabled = !generating) {
            Icon(Icons.AutoMirrored.Filled.Send, contentDescription = stringResource(R.string.send))
        }
    }
}

@Composable
private fun TurnView(turn: ChatTurn, generating: Boolean) {
    val surfaces by turn.surfaces.collectAsState()
    Column(Modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(8.dp)) {
        if (!turn.hidden) {
            Surface(
                Modifier.align(Alignment.End),
                shape = RoundedCornerShape(12.dp),
                color = MaterialTheme.colorScheme.primaryContainer
            ) { Text(turn.prompt, Modifier.padding(12.dp)) }
        }
        for (part in turn.parts) {
            when (part) {
                is ChatPart.Text -> Text(part.text)

                is ChatPart.Surface -> surfaces.firstOrNull { it.id == part.id }?.let { model ->
                    // The components wait while an answer is coming; touches stop at the overlay.
                    Box(Modifier.alpha(if (generating) DISABLED_ALPHA else 1f)) {
                        CompositionLocalProvider(LocalConfettiKey provides Triple(turn.id, turn.retries, part.id)) {
                            A2uiSurface(model)
                        }
                        if (generating) Box(Modifier.matchParentSize().blockTouches())
                    }
                }
            }
        }
        if (turn.retries > 0 && turn.error == null) {
            Text(
                pluralStringResource(R.plurals.chat_retried, turn.retries, turn.retries),
                style = MaterialTheme.typography.bodySmall
            )
        }
        turn.error?.let { Text(it.text(), color = MaterialTheme.colorScheme.error) }
    }
}

private fun Modifier.blockTouches(): Modifier = pointerInput(Unit) {
    awaitPointerEventScope {
        while (true) awaitPointerEvent().changes.forEach { it.consume() }
    }
}
