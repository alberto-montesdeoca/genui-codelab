package com.verygoodventures.genui.app.travel

import androidx.activity.ComponentActivity
import androidx.compose.ui.test.hasSetTextAction
import androidx.compose.ui.test.junit4.v2.createAndroidComposeRule
import androidx.compose.ui.test.onAllNodesWithText
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performTextInput
import androidx.lifecycle.ViewModelProvider
import androidx.lifecycle.ViewModelStore
import androidx.lifecycle.viewmodel.initializer
import androidx.lifecycle.viewmodel.viewModelFactory
import com.verygoodventures.genui.agentapi.AgentEvent
import com.verygoodventures.genui.app.AgentSessionFactory
import com.verygoodventures.genui.app.a2ui.UrlOpener
import com.verygoodventures.genui.app.chat.ChatKind
import com.verygoodventures.genui.app.chat.ChatViewModel
import com.verygoodventures.genui.app.helpers.FakeAgent
import com.verygoodventures.genui.app.ui.theme.GenUiTheme
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonObject
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class TravelBookingScreenTest {
    @get:Rule
    val compose = createAndroidComposeRule<ComponentActivity>()

    private val appJob = Job()
    private val store = ViewModelStore()

    @After
    fun tearDown() {
        store.clear()
        appJob.cancel()
    }

    private fun message(json: String) = AgentEvent.A2ui(Json.parseToJsonElement(json) as JsonObject)

    @Test
    fun `chats with the travel agent and draws its own components`() {
        val fake = FakeAgent(
            listOf(
                listOf(
                    AgentEvent.Text("Where to?"),
                    message(
                        """{"version":"v0.9","createSurface":{"surfaceId":"s1","catalogId":"travel-booking/v1"}}"""
                    ),
                    message(
                        """{"version":"v0.9","updateDataModel":{"surfaceId":"s1","path":"/booking","value":{"flight":""}}}"""
                    ),
                    message(
                        """{"version":"v0.9","updateComponents":{"surfaceId":"s1","components":[
                        {"id":"root","component":"OptionsCard","title":"Flights to Lisbon",
                         "selected":{"path":"/booking/flight"},
                         "options":[{"value":"tap","title":"TAP","price":"150 EUR"}]}]}}"""
                    ),
                    AgentEvent.Done
                )
            )
        )
        val factory = viewModelFactory {
            initializer {
                ChatViewModel(
                    ChatKind.TRAVEL,
                    AgentSessionFactory(fake.client),
                    UrlOpener { },
                    CoroutineScope(Dispatchers.Default + appJob)
                )
            }
        }
        val viewModel = ViewModelProvider.create(store, factory)[ChatViewModel::class]
        compose.setContent { GenUiTheme { TravelBookingScreen(onBack = {}, viewModel = viewModel) } }
        compose.onNodeWithText("Travel booking").assertExists()

        compose.onNode(hasSetTextAction()).performTextInput("Lisbon")
        compose.onNodeWithContentDescription("Send").performClick()

        compose.waitUntil(5_000) { compose.onAllNodesWithText("TAP").fetchSemanticsNodes().isNotEmpty() }
        compose.onNodeWithText("Where to?").assertExists()
        compose.onNodeWithText("Flights to Lisbon").assertExists()
        assertEquals("""{"agentId":"travel","protocol":"0.9"}""", fake.received.first().body.toString())
        assertEquals("""{"text":"Lisbon"}""", fake.messages.single().body.toString())
    }

    @Test
    fun `shows the hint`() {
        val fake = FakeAgent()
        val factory = viewModelFactory {
            initializer {
                ChatViewModel(
                    ChatKind.TRAVEL,
                    AgentSessionFactory(fake.client),
                    UrlOpener { },
                    CoroutineScope(Dispatchers.Default + appJob)
                )
            }
        }
        val viewModel = ViewModelProvider.create(store, factory)[ChatViewModel::class]
        compose.setContent { GenUiTheme { TravelBookingScreen(onBack = {}, viewModel = viewModel) } }

        compose.onNodeWithText("Where do you want to go?").assertExists()
    }
}
