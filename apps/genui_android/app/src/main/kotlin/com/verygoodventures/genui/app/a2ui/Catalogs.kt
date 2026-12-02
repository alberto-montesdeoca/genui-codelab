package com.verygoodventures.genui.app.a2ui

import androidx.a2ui.compose.ui.A2uiCatalog
import androidx.a2ui.compose.ui.catalog.A2uiBasicCatalogV1
import androidx.a2ui.model.protocol.A2uiExecutionContext
import androidx.compose.material3.Text
import androidx.compose.material3.a2ui.catalog.MaterialA2uiBasicCatalogV1Defaults
import androidx.compose.material3.a2ui.catalog.materialA2uiBasicCatalogV1
import coil3.compose.AsyncImage

/**
 * The Material 3 basic catalog (protocol v0.9). Images load with Coil; video and audio show their link, as the
 * library bundles no player. The formatting functions use the library defaults, which follow the device locale.
 */
fun basicCatalog(urlOpener: UrlOpener): A2uiCatalog = materialA2uiBasicCatalogV1(
    image = MaterialA2uiBasicCatalogV1Defaults.image { url, description, scale, modifier, onError ->
        AsyncImage(
            model = url,
            contentDescription = description,
            contentScale = scale,
            modifier = modifier,
            onError = { state -> onError(state.result.throwable) }
        )
    },
    video = MaterialA2uiBasicCatalogV1Defaults.video { url, modifier, _ -> Text(url, modifier) },
    audioPlayer = MaterialA2uiBasicCatalogV1Defaults.audioPlayer { url, _, modifier, _ -> Text(url, modifier) },
    functions = object : A2uiBasicCatalogV1.Functions {
        override fun openUrl(url: String, executionContext: A2uiExecutionContext) {
            urlOpener.open(url)
        }
    }
)
