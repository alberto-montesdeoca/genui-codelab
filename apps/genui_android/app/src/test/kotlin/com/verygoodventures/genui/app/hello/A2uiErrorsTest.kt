package com.verygoodventures.genui.app.hello

import androidx.compose.foundation.layout.Column
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.a2ui.A2uiSurface
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.ui.test.junit4.v2.createComposeRule
import com.verygoodventures.genui.app.a2ui.A2uiBridge
import com.verygoodventures.genui.app.a2ui.UrlOpener
import com.verygoodventures.genui.app.a2ui.basicCatalog
import com.verygoodventures.genui.app.helpers.await
import com.verygoodventures.genui.app.helpers.settle
import java.util.concurrent.CopyOnWriteArrayList
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.jsonObject
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

private const val CATALOG = "https://a2ui.org/specification/v0_9/catalogs/basic/catalog.json"

private const val CREATE = """{"version":"v0.9","createSurface":{"surfaceId":"test","catalogId":"$CATALOG"}}"""

private fun update(components: String) =
    """{"version":"v0.9","updateComponents":{"surfaceId":"test","components":[$components]}}"""

private const val UNKNOWN_TYPE = """
    {"id":"root","component":"Column","children":["greeting"]},
    {"id":"greeting","component":"Foo","text":"Hello"}
"""
private const val MISSING_CHILD = """{"id":"root","component":"Column","children":["nadie"]}"""
private const val CYCLE = """
    {"id":"root","component":"Column","children":["a"]},
    {"id":"a","component":"Column","children":["b"]},
    {"id":"b","component":"Column","children":["a"]}
"""

/**
 * Ports the six cases of the Flutter `a2ui_errors_test.dart`. The library never throws: every problem, those
 * Dart reports through `onError` and those it throws only under a `ValidationConfig`, arrives as an error
 * message, which is what the Hello A2UI banner shows.
 */
@RunWith(RobolectricTestRunner::class)
class A2uiErrorsTest {
    @get:Rule
    val compose = createComposeRule()

    private val errors = CopyOnWriteArrayList<String>()
    private val messages = CopyOnWriteArrayList<String>()
    private val bridge = A2uiBridge(listOf(basicCatalog(UrlOpener { })), onAction = {}, onError = {
        errors += it.code
        messages += it.message
    })

    @After
    fun tearDown() = bridge.close()

    private fun render(components: String): List<String> {
        compose.setContent {
            val surfaces by bridge.surfaces.collectAsState()
            MaterialTheme {
                Column { surfaces.forEach { surface -> key(surface.id) { A2uiSurface(surface) } } }
            }
        }
        listOf(CREATE, update(components)).forEach { bridge.process(Json.parseToJsonElement(it).jsonObject) }
        await { bridge.surfaces.value.any { it.id == "test" } }
        settle()
        compose.waitForIdle()
        return errors.toList()
    }

    @Test
    fun `unknown type is reported`() = assertEquals(listOf("VALIDATION_FAILED"), render(UNKNOWN_TYPE))

    @Test
    fun `missing child is not reported at all`() = assertEquals(emptyList<String>(), render(MISSING_CHILD))

    @Test
    fun `cycle is reported and never rendered`() {
        assertEquals(listOf("VALIDATION_FAILED"), render(CYCLE))
        assertEquals(1, messages.count { it.startsWith("Cyclic reference at component") })
    }

    @Test
    fun `a template that lists itself is a cycle`() {
        val template = """{"id":"root","component":"List","children":{"componentId":"root","path":"/items"}}"""
        assertEquals(listOf("VALIDATION_FAILED"), render(template))
    }

    @Test
    fun `a cycle closed by a later update is rejected too`() {
        render("""{"id":"root","component":"Column","children":["a"]},{"id":"a","component":"Text","text":"x"}""")
        bridge.process(
            Json.parseToJsonElement(update("""{"id":"a","component":"Column","children":["root"]}""")).jsonObject
        )

        assertEquals(listOf("VALIDATION_FAILED"), errors.toList())
    }

    @Test
    fun `nothing throws`() {
        listOf(UNKNOWN_TYPE, MISSING_CHILD, CYCLE).forEach { components ->
            bridge.process(Json.parseToJsonElement(CREATE).jsonObject)
            bridge.process(Json.parseToJsonElement(update(components)).jsonObject)
        }
    }
}
