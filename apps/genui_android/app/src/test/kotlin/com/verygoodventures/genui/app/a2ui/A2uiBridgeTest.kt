package com.verygoodventures.genui.app.a2ui

import androidx.a2ui.model.protocol.A2uiClientErrorMessage
import androidx.compose.foundation.layout.Column
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.a2ui.A2uiSurface
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.ui.test.hasSetTextAction
import androidx.compose.ui.test.isToggleable
import androidx.compose.ui.test.junit4.v2.createComposeRule
import androidx.compose.ui.test.onAllNodesWithText
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performTextInput
import com.verygoodventures.genui.agentapi.AgentEvent
import com.verygoodventures.genui.agentapi.AgentSession
import com.verygoodventures.genui.agentapi.UI_GENERATOR_AGENT_ID
import com.verygoodventures.genui.app.helpers.FakeAgent
import java.util.concurrent.CopyOnWriteArrayList
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.flow.toList
import kotlinx.coroutines.launch
import kotlinx.coroutines.runBlocking
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import kotlinx.serialization.json.put
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

/** The bridge on what the backend serves for protocol v0.9: `transcript.ndjson` comes from the Dart tests. */
@RunWith(RobolectricTestRunner::class)
class A2uiBridgeTest {
    @get:Rule
    val compose = createComposeRule()

    private val job = Job()
    private val scope = CoroutineScope(Dispatchers.Default + job)
    private val fake = FakeAgent(answers = listOf(transcript(), listOf(AgentEvent.Done)))
    private val session = AgentSession(fake.client, UI_GENERATOR_AGENT_ID, protocol = "0.9")
    private val errors = CopyOnWriteArrayList<A2uiClientErrorMessage>()
    private lateinit var bridge: A2uiBridge

    @Before
    fun setUp() {
        bridge = A2uiBridge(
            catalogs = listOf(basicCatalog(UrlOpener { })),
            onAction = { action -> scope.launch { session.sendAction(action).toList() } },
            onError = { errors += it }
        )
        compose.setContent {
            val surfaces by bridge.surfaces.collectAsState()
            MaterialTheme {
                Column {
                    surfaces.forEach { surface -> key(surface.id) { A2uiSurface(surface) } }
                }
            }
        }
    }

    @After
    fun tearDown() {
        bridge.close()
        job.cancel()
    }

    @Test
    fun `turns the transcript into a surface`() {
        play()

        awaitText("Hello, A2UI!")
        awaitText("Submit")
        assertEquals(listOf("hello"), bridge.surfaces.value.map { it.id })
        assertEquals(listOf("""{"agentId":"ui-generator","protocol":"0.9"}"""), createBodies())
    }

    @Test
    fun `applies data model writes from the agent`() {
        play()
        awaitText("Hello, A2UI!")

        bridge.process(
            parse("""{"version":"v0.9","updateDataModel":{"surfaceId":"hello","path":"/form/name","value":"Ada"}}""")
        )

        awaitText("Ada")
    }

    @Test
    fun `sends the action the backend expects for a button press`() {
        play()
        awaitText("Hello, A2UI!")

        compose.onNode(hasSetTextAction()).performTextInput("Ada")
        compose.onNode(isToggleable()).performClick()
        compose.onNodeWithText("Submit").performClick()

        compose.waitUntil(TIMEOUT) { fake.actions.isNotEmpty() }
        val body = fake.actions.single().body!!.jsonObject
        assertEquals(setOf("version", "action"), body.keys)
        assertEquals("v0.9", body.getValue("version").jsonPrimitive.content)
        val action = body.getValue("action").jsonObject
        val timestamp = action.getValue("timestamp").jsonPrimitive.content
        assertTrue(timestamp, Regex("""\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}\.\d{3}Z""").matches(timestamp))
        assertEquals(
            buildJsonObject {
                put("name", "submit")
                put("surfaceId", "hello")
                put("sourceComponentId", "submit")
                put("timestamp", timestamp)
                put(
                    "context",
                    buildJsonObject {
                        put("name", "Ada")
                        put("accepted", true)
                    }
                )
            },
            action
        )
    }

    @Test
    fun `drops events after it is closed`() {
        bridge.close()

        play()

        compose.waitForIdle()
        assertEquals(emptyList<String>(), bridge.surfaces.value.map { it.id })
    }

    @Test
    fun `reports a malformed message without crashing`() {
        bridge.process(parse("""{"version":"v1.0","createSurface":{"surfaceId":"x","catalogId":"y"}}"""))
        bridge.process(parse("""{"version":"v0.9","createSurface":{"surfaceId":"bad","catalogId":"${CATALOG_ID}"}}"""))
        bridge.process(
            parse(
                """{"version":"v0.9","updateComponents":{"surfaceId":"bad","components":[{"id":"root","component":"Hologram"}]}}"""
            )
        )

        compose.waitUntil(TIMEOUT) { errors.size == 2 }
        assertEquals(setOf("__global__", "bad"), errors.map { it.surfaceId }.toSet())
        assertTrue(errors.all { it.code == "VALIDATION_FAILED" })
    }

    private fun play() = runBlocking {
        session.send("a form").toList().forEach { event ->
            if (event is AgentEvent.A2ui) bridge.process(event.message)
        }
    }

    private fun createBodies() = fake.received.filter { it.path == "/v1/sessions" }.map { it.body.toString() }

    private fun awaitText(text: String) = compose.waitUntil(TIMEOUT) {
        compose.onAllNodesWithText(text).fetchSemanticsNodes().isNotEmpty()
    }

    private fun parse(json: String): JsonObject = Json.parseToJsonElement(json).jsonObject

    private fun transcript(): List<AgentEvent> = javaClass.getResourceAsStream("/a2ui/v0_9/transcript.ndjson")!!
        .bufferedReader()
        .readLines()
        .filter { it.isNotBlank() }
        .map { AgentEvent.fromJson(parse(it)) }

    private companion object {
        const val TIMEOUT = 5_000L
        const val CATALOG_ID = "https://a2ui.org/specification/v0_9/catalogs/basic/catalog.json"
    }
}
