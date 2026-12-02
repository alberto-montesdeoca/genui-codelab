package com.verygoodventures.genui.app.hello

import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Scaffold
import androidx.compose.material3.SnackbarHost
import androidx.compose.material3.SnackbarHostState
import androidx.compose.material3.a2ui.A2uiSurface
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalResources
import androidx.compose.ui.res.stringResource
import com.verygoodventures.genui.app.R
import com.verygoodventures.genui.app.a2ui.A2uiBridge
import com.verygoodventures.genui.app.a2ui.UrlOpener
import com.verygoodventures.genui.app.a2ui.basicCatalog
import com.verygoodventures.genui.app.ui.BackTopBar
import com.verygoodventures.genui.app.ui.ErrorBanner
import com.verygoodventures.genui.app.ui.ReadableWidth
import kotlinx.coroutines.launch
import kotlinx.serialization.json.contentOrNull
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun HelloA2uiScreen(urlOpener: UrlOpener, onBack: () -> Unit) {
    val snackbar = remember { SnackbarHostState() }
    val scope = rememberCoroutineScope()
    var error by remember { mutableStateOf<String?>(null) }
    val resources = LocalResources.current
    val bridge = remember {
        A2uiBridge(
            catalogs = listOf(basicCatalog(urlOpener)),
            onAction = { envelope ->
                val action = envelope.getValue("action").jsonObject
                if (action.getValue("name").jsonPrimitive.content == "submit") {
                    val form = action.getValue("context").jsonObject
                    val name = form["name"]?.jsonPrimitive?.contentOrNull.orEmpty()
                    val accepted = form["accepted"]?.jsonPrimitive?.contentOrNull.orEmpty()
                    val message = resources.getString(R.string.hello_greeting, name, accepted)
                    scope.launch { snackbar.showSnackbar(message) }
                }
            },
            onError = { error = "${it.code}: ${it.message}" }
        )
    }
    DisposableEffect(bridge) { onDispose { bridge.close() } }
    LaunchedEffect(bridge) { helloMessages.forEach(bridge::process) }

    Scaffold(
        topBar = { BackTopBar(stringResource(R.string.demo_hello_title), onBack) },
        snackbarHost = { SnackbarHost(snackbar) }
    ) { padding ->
        ReadableWidth(Modifier.padding(padding)) {
            Column {
                error?.let { ErrorBanner(it) }
                val surfaces by bridge.surfaces.collectAsState()
                surfaces.forEach { surface -> key(surface.id) { A2uiSurface(surface) } }
            }
        }
    }
}
