package com.verygoodventures.genui.app.spike

import androidx.a2ui.compose.runtime.A2uiComponentProperties
import androidx.a2ui.compose.runtime.A2uiComponentScope
import androidx.a2ui.compose.runtime.A2uiMessageParser
import androidx.a2ui.compose.runtime.A2uiProperty
import androidx.a2ui.compose.ui.A2uiCatalog
import androidx.a2ui.compose.ui.A2uiComponent
import androidx.a2ui.compose.ui.A2uiMessageProcessor
import androidx.a2ui.compose.ui.catalog.A2uiBasicCatalogV1
import androidx.a2ui.model.processor.A2uiMessageProcessor
import androidx.a2ui.model.processor.processInput
import androidx.a2ui.model.protocol.A2uiClientErrorMessage
import androidx.a2ui.model.protocol.A2uiClientEventMessage
import androidx.a2ui.model.protocol.A2uiClientToServerMessage
import androidx.a2ui.model.protocol.A2uiExecutionContext
import androidx.a2ui.model.protocol.A2uiProtocolConstants
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.material3.Button
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.a2ui.A2uiSurface
import androidx.compose.material3.a2ui.catalog.MaterialA2uiBasicCatalogV1Defaults
import androidx.compose.material3.a2ui.catalog.materialA2uiBasicCatalogV1
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.ui.Modifier
import androidx.compose.ui.test.hasSetTextAction
import androidx.compose.ui.test.isToggleable
import androidx.compose.ui.test.junit4.v2.createComposeRule
import androidx.compose.ui.test.onAllNodesWithText
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performTextInput
import java.util.concurrent.CopyOnWriteArrayList
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.CoroutineStart
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.launch
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

/**
 * Spike of `androidx.a2ui` 1.0.0-alpha02 on hand-written v0.9 fixtures.
 *
 * - Input: `processInput(A2uiMessageParser(), jsonText)`, one JSON object per call; the processor
 *   must be drained with `collectMessages()`. `v0.9` and `v0.9.1` both parse.
 * - Output: `outboundEvents` emits Kotlin objects, not JSON. A button press is an
 *   [A2uiClientEventMessage] (`type` = event name, `componentId`, epoch-millis `timestamp`,
 *   `context` already resolved). The bridge must wrap it as
 *   `{"version":"v0.9","action":{name,surfaceId,sourceComponentId,timestamp(ISO),context}}`.
 * - Bad input never throws: it becomes an [A2uiClientErrorMessage] (`code`, `surfaceId`,
 *   `message`, `context.path`) on `outboundEvents`; the Hello A2UI banner reads those.
 * - Custom catalogs: `A2uiCatalog(id, components, functions)` with `A2uiComponent`s.
 * - minSdk is 24 for all five artifacts. The docs' `urlOpener`/`messageFormatter` parameters of
 *   `materialA2uiBasicCatalogV1` do not exist in alpha02: it takes an
 *   [A2uiBasicCatalogV1.Functions] (only `openUrl` is abstract) and image/video/audio renderers.
 */
@RunWith(RobolectricTestRunner::class)
class A2uiSpikeTest {
    @get:Rule
    val compose = createComposeRule()

    private val job = Job()
    private val scope = CoroutineScope(Dispatchers.Default + job)
    private val parser = A2uiMessageParser()
    private val outbound = CopyOnWriteArrayList<A2uiClientToServerMessage>()
    private val basicCatalog = basicCatalog()
    private lateinit var processor: A2uiMessageProcessor

    @Before
    fun setUp() {
        processor = A2uiMessageProcessor(catalogs = listOf(basicCatalog, CUSTOM_CATALOG))
        scope.launch { processor.collectMessages() }
        scope.launch(start = CoroutineStart.UNDISPATCHED) {
            processor.outboundEvents.collect { outbound += it }
        }
        compose.setContent {
            val surfaces by processor.activeSurfaces.collectAsState()
            MaterialTheme {
                Column {
                    surfaces.forEach { surface -> key(surface.id) { A2uiSurface(surface) } }
                }
            }
        }
    }

    @After
    fun tearDown() {
        job.cancel()
    }

    @Test
    fun surfaceBuildsFromNdjsonLinesOneAtATime() {
        val (create, data, components) = fixture("hello.ndjson")

        feed(create, data)
        compose.waitUntil(TIMEOUT) { processor.activeSurfaces.value.any { it.id == "hello" } }
        assertTrue(compose.onAllNodesWithText("Hello, A2UI!").fetchSemanticsNodes().isEmpty())

        feed(components)
        awaitText("Hello, A2UI!")
        awaitText("Submit")
    }

    @Test
    fun textFieldWriteReachesTheActionContext() {
        feed(*fixture("hello.ndjson").toTypedArray())
        awaitText("Hello, A2UI!")

        compose.onNode(hasSetTextAction()).performTextInput("Ada")
        compose.onNode(isToggleable()).performClick()
        compose.onNodeWithText("Submit").performClick()

        compose.waitUntil(TIMEOUT) { outbound.isNotEmpty() }
        val action = outbound.single() as A2uiClientEventMessage
        assertEquals("submit", action.type)
        assertEquals("hello", action.surfaceId)
        assertEquals("submit", action.componentId)
        assertTrue(action.timestamp > 0)
        assertEquals(mapOf("name" to "Ada", "accepted" to true), action.context)
    }

    @Test
    fun agentDataModelUpdateReachesTheTextField() {
        feed(*fixture("hello.ndjson").toTypedArray())
        awaitText("Hello, A2UI!")

        feed("""{"version":"v0.9","updateDataModel":{"surfaceId":"hello","path":"/form/name","value":"Server"}}""")

        awaitText("Server")
    }

    @Test
    fun customComponentBindsDataThenDispatchesTheAction() {
        feed(*fixture("custom.ndjson").toTypedArray())
        awaitText("Rome")

        compose.onNodeWithText("Rome").performClick()

        awaitText("Selected: Rome")
        compose.waitUntil(TIMEOUT) { outbound.isNotEmpty() }
        val action = outbound.single() as A2uiClientEventMessage
        assertEquals("picked", action.type)
        assertEquals("trip", action.surfaceId)
        assertEquals(mapOf("choice" to "Rome"), action.context)
    }

    @Test
    fun basicCatalogMatchesDartV09() {
        assertEquals("https://a2ui.org/specification/v0_9/catalogs/basic/catalog.json", basicCatalog.id)
        assertEquals("v0.9", A2uiProtocolConstants.PROTOCOL_VERSION)
        assertEquals(DART_BASIC_COMPONENTS, basicCatalog.components.map { it.name }.sorted())
        assertEquals(DART_BASIC_FUNCTIONS, basicCatalog.functions.map { it.definition.name }.sorted())
    }

    @Test
    fun v091IsAcceptedLikeV09() {
        feed("""{"version":"v0.9.1","createSurface":{"surfaceId":"s91","catalogId":"${basicCatalog.id}"}}""")

        compose.waitUntil(TIMEOUT) { processor.activeSurfaces.value.any { it.id == "s91" } }
        assertTrue(outbound.isEmpty())
    }

    @Test
    fun badMessagesBecomeOutboundErrorsAndNeverThrow() {
        feed(fixture("bad_version.json").single())
        feed(fixture("not_json.json").single())
        feed("""{"version":"v0.9","createSurface":{"surfaceId":"nope","catalogId":"missing"}}""")
        feed(*fixture("unknown_component.ndjson").toTypedArray())
        feed(
            """{"version":"v0.9","createSurface":{"surfaceId":"v1","catalogId":"${basicCatalog.id}"}}""",
            """{"version":"v0.9","updateComponents":{"surfaceId":"v1","components":[{"id":"root","component":"Text","text":{"@path":"/x"}}]}}"""
        )

        compose.waitUntil(TIMEOUT) { outbound.size == 5 }
        val errors = outbound.map { it as A2uiClientErrorMessage }
        assertEquals(
            setOf(
                Triple("__global__", "VALIDATION_FAILED", "/version"),
                Triple("__global__", "VALIDATION_FAILED", "/"),
                Triple("nope", "RUNTIME_ERROR", null),
                Triple("bad", "VALIDATION_FAILED", "/components/root"),
                Triple("v1", "VALIDATION_FAILED", "/components/root/text")
            ),
            errors.map { Triple(it.surfaceId, it.code, it.context["path"]) }.toSet()
        )
    }

    private fun feed(vararg lines: String) = lines.forEach { processor.processInput(parser, it) }

    private fun awaitText(text: String) = compose.waitUntil(TIMEOUT) {
        compose.onAllNodesWithText(text).fetchSemanticsNodes().isNotEmpty()
    }

    private fun fixture(name: String): List<String> = javaClass.getResourceAsStream("/a2ui/v0_9/$name")!!
        .bufferedReader()
        .readLines()
        .filter { it.isNotBlank() }

    private companion object {
        const val TIMEOUT = 5_000L

        val DART_BASIC_COMPONENTS = listOf(
            "AudioPlayer", "Button", "Card", "CheckBox", "ChoicePicker", "Column", "DateTimeInput",
            "Divider", "Icon", "Image", "List", "Modal", "Row", "Slider", "Tabs", "Text", "TextField", "Video"
        )
        val DART_BASIC_FUNCTIONS = listOf(
            "and", "email", "formatCurrency", "formatDate", "formatNumber", "formatString", "length", "not",
            "numeric", "openUrl", "or", "pluralize", "regex", "required"
        )

        val CUSTOM_CATALOG: A2uiCatalog = A2uiCatalog(
            catalogId = "spike/custom/v1",
            components = listOf(ChoiceComponent),
            functions = emptyList()
        )

        fun basicCatalog(): A2uiCatalog = materialA2uiBasicCatalogV1(
            image = MaterialA2uiBasicCatalogV1Defaults.image { _, _, _, _, _ -> },
            video = MaterialA2uiBasicCatalogV1Defaults.video { _, _, _ -> },
            audioPlayer = MaterialA2uiBasicCatalogV1Defaults.audioPlayer { _, _, _, _ -> },
            functions = object : A2uiBasicCatalogV1.Functions {
                override fun openUrl(url: String, executionContext: A2uiExecutionContext) = Unit
            }
        )
    }
}

/** Radio-like picker: writes `selected` first, then dispatches `action` with the new value in context. */
private object ChoiceComponent : A2uiComponent {
    private val optionsProp = A2uiProperty.stringList("options", required = true)
    private val selectedProp = A2uiProperty.dynamicString("selected")
    private val actionProp = A2uiProperty.action("action")

    override val name = "Choice"
    override val description = "Picks one option."
    override val properties = listOf(optionsProp, selectedProp, actionProp)

    @Composable
    override fun A2uiComponentScope.Content(properties: A2uiComponentProperties, modifier: Modifier) {
        val selected = properties.bind(selectedProp).orEmpty()
        val write = properties.bindUpdater(selectedProp)
        val action = properties[actionProp]
        Row(modifier) {
            properties[optionsProp].orEmpty().forEach { option ->
                Button(
                    onClick = {
                        write?.invoke(option)
                        action?.let { dispatchAction(it) }
                    }
                ) { Text(option) }
            }
            Text("Selected: $selected")
        }
    }
}
