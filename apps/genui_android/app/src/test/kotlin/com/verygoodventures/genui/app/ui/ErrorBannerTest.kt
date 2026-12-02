package com.verygoodventures.genui.app.ui

import androidx.compose.ui.test.junit4.v2.createComposeRule
import androidx.compose.ui.test.onNodeWithText
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class ErrorBannerTest {
    @get:Rule
    val compose = createComposeRule()

    @Test
    fun `shows the message`() {
        compose.setContent { ErrorBanner("VALIDATION_FAILED: nope") }

        compose.onNodeWithText("VALIDATION_FAILED: nope").assertExists()
    }
}
