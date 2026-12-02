package com.verygoodventures.genui.app.canvas

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.consumeWindowInsets
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Button
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.a2ui.A2uiSurface
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.dp
import com.verygoodventures.genui.app.R
import com.verygoodventures.genui.app.ui.BackTopBar
import com.verygoodventures.genui.app.ui.ErrorBanner
import com.verygoodventures.genui.app.ui.ReadableWidth
import com.verygoodventures.genui.app.ui.text

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun CanvasScreen(viewModel: CanvasViewModel, onBack: () -> Unit) {
    val state by viewModel.state.collectAsState()
    val surfaces by viewModel.surfaces.collectAsState()
    // Back from the result page and system back both start over; from the prompt page they leave.
    BackHandler(enabled = state.showingResult) { viewModel.back() }

    Scaffold(
        topBar = {
            if (state.showingResult) {
                BackTopBar(stringResource(R.string.canvas_result_title), viewModel::back)
            } else {
                BackTopBar(stringResource(R.string.demo_canvas_title), onBack)
            }
        }
    ) { padding ->
        ReadableWidth(Modifier.padding(padding).consumeWindowInsets(padding).imePadding()) {
            if (state.showingResult) {
                Column {
                    state.error?.let { ErrorBanner(it.text()) }
                    Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                        when {
                            surfaces.isNotEmpty() -> Column(
                                Modifier.fillMaxSize().verticalScroll(rememberScrollState())
                            ) {
                                surfaces.forEach { surface -> key(surface.id) { A2uiSurface(surface) } }
                            }

                            state.error != null -> Unit

                            state.done -> Text(stringResource(R.string.canvas_no_ui))

                            else -> CircularProgressIndicator()
                        }
                    }
                }
            } else {
                PromptPage(state.prompt, viewModel::onPromptChange, viewModel::send)
            }
        }
    }
}

@Composable
private fun PromptPage(prompt: String, onChange: (String) -> Unit, onSend: () -> Unit) {
    Column(Modifier.fillMaxSize().padding(16.dp)) {
        OutlinedTextField(
            value = prompt,
            onValueChange = onChange,
            modifier = Modifier.fillMaxWidth().weight(1f),
            placeholder = { Text(stringResource(R.string.canvas_hint)) }
        )
        Spacer(Modifier.height(16.dp))
        Button(onClick = onSend, modifier = Modifier.fillMaxWidth()) { Text(stringResource(R.string.send)) }
    }
}
