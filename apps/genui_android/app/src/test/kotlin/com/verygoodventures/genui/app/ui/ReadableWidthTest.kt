package com.verygoodventures.genui.app.ui

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.test.assertWidthIsEqualTo
import androidx.compose.ui.test.junit4.v2.createComposeRule
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.unit.dp
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
class ReadableWidthTest {
    @get:Rule
    val compose = createComposeRule()

    @Test
    @Config(qualifiers = "w1200dp-h800dp")
    fun `caps the content on a wide window`() {
        compose.setContent { ReadableWidth { Fill() } }

        compose.onNodeWithTag("content").assertWidthIsEqualTo(840.dp)
    }

    @Test
    @Config(qualifiers = "w400dp-h800dp")
    fun `uses the whole width of a narrow window`() {
        compose.setContent { ReadableWidth { Fill() } }

        compose.onNodeWithTag("content").assertWidthIsEqualTo(400.dp)
    }

    @Composable
    private fun Fill() = Box(Modifier.fillMaxSize().testTag("content"))
}
