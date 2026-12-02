package com.verygoodventures.genui.travel

import androidx.a2ui.compose.runtime.A2uiMessageParser
import androidx.a2ui.compose.ui.A2uiMessageProcessor
import androidx.a2ui.model.catalog.functions.A2uiUrlOpener
import androidx.a2ui.model.processor.A2uiMessageProcessor
import androidx.a2ui.model.processor.processInput
import androidx.a2ui.model.protocol.A2uiClientEventMessage
import androidx.a2ui.model.protocol.A2uiClientToServerMessage
import androidx.compose.foundation.layout.Column
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.a2ui.A2uiSurface
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.ui.test.junit4.v2.createComposeRule
import androidx.compose.ui.test.onAllNodesWithText
import java.util.concurrent.CopyOnWriteArrayList
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.CoroutineStart
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.launch
import org.junit.After
import org.junit.Before
import org.junit.Rule

/** Counts the confirmations it has seen, as the chat view model does. */
class RecordingTracker : ConfettiTracker {
    val seen = mutableListOf<Any>()

    override fun firstShow(instance: Any): Boolean = seen.none { it == instance }.also { if (it) seen += instance }
}

/** Mounts the travel catalog on the real processor and records what the surface sends back. */
abstract class TravelTestBase {
    @get:Rule
    val compose = createComposeRule()

    protected val tracker = RecordingTracker()
    protected val outbound = CopyOnWriteArrayList<A2uiClientToServerMessage>()
    private val job = Job()
    private val scope = CoroutineScope(Dispatchers.Default + job)
    private val parser = A2uiMessageParser()
    protected lateinit var processor: A2uiMessageProcessor

    @Before
    fun mount() {
        processor = A2uiMessageProcessor(catalogs = listOf(travelCatalog(tracker, A2uiUrlOpener { })))
        scope.launch { processor.collectMessages() }
        scope.launch(start = CoroutineStart.UNDISPATCHED) { processor.outboundEvents.collect { outbound += it } }
        compose.setContent {
            val surfaces by processor.activeSurfaces.collectAsState()
            MaterialTheme {
                Column {
                    surfaces.forEach { surface ->
                        key(surface.id) {
                            CompositionLocalProvider(LocalConfettiKey provides surface.id) { A2uiSurface(surface) }
                        }
                    }
                }
            }
        }
    }

    @After
    fun unmount() {
        job.cancel()
    }

    /** Creates surface [surfaceId] with [data] at `/` and one root component, given as JSON. */
    protected fun show(root: String, data: String = "{}", surfaceId: String = "trip") {
        feed(
            """{"version":"v0.9","createSurface":{"surfaceId":"$surfaceId","catalogId":"$TRAVEL_CATALOG_ID"}}""",
            """{"version":"v0.9","updateDataModel":{"surfaceId":"$surfaceId","path":"/","value":$data}}""",
            """{"version":"v0.9","updateComponents":{"surfaceId":"$surfaceId","components":[$root]}}"""
        )
    }

    protected fun feed(vararg lines: String) = lines.forEach { processor.processInput(parser, it) }

    protected fun awaitText(text: String) = compose.waitUntil(TIMEOUT) {
        compose.onAllNodesWithText(text).fetchSemanticsNodes().isNotEmpty()
    }

    protected fun awaitAction(): A2uiClientEventMessage {
        compose.waitUntil(TIMEOUT) { outbound.isNotEmpty() }
        return outbound.removeAt(0) as A2uiClientEventMessage
    }

    protected companion object {
        const val TIMEOUT = 5_000L
    }
}
