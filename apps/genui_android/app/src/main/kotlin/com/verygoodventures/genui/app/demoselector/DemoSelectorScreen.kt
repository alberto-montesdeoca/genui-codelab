package com.verygoodventures.genui.app.demoselector

import androidx.annotation.StringRes
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import androidx.compose.material.icons.automirrored.filled.Send
import androidx.compose.material.icons.filled.Create
import androidx.compose.material.icons.filled.Info
import androidx.compose.material.icons.filled.Place
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.ListItem
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.res.stringResource
import androidx.navigation3.runtime.NavKey
import com.verygoodventures.genui.app.R
import com.verygoodventures.genui.app.navigation.Canvas
import com.verygoodventures.genui.app.navigation.Chat
import com.verygoodventures.genui.app.navigation.HelloA2ui
import com.verygoodventures.genui.app.navigation.TravelBooking
import com.verygoodventures.genui.app.ui.ReadableWidth

private class Demo(@StringRes val title: Int, @StringRes val subtitle: Int, val icon: ImageVector, val route: NavKey)

private val demos = listOf(
    Demo(R.string.demo_hello_title, R.string.demo_hello_subtitle, Icons.Default.Info, HelloA2ui),
    Demo(R.string.demo_canvas_title, R.string.demo_canvas_subtitle, Icons.Default.Create, Canvas),
    Demo(R.string.demo_chat_title, R.string.demo_chat_subtitle, Icons.AutoMirrored.Filled.Send, Chat),
    Demo(R.string.demo_travel_title, R.string.demo_travel_subtitle, Icons.Default.Place, TravelBooking)
)

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun DemoSelectorScreen(onOpen: (NavKey) -> Unit) {
    Scaffold(topBar = { TopAppBar(title = { Text(stringResource(R.string.demo_selector_title)) }) }) { padding ->
        ReadableWidth(Modifier.padding(padding)) {
            LazyColumn {
                items(demos) { demo ->
                    ListItem(
                        modifier = Modifier.clickable { onOpen(demo.route) },
                        supportingContent = { Text(stringResource(demo.subtitle)) },
                        leadingContent = { Icon(demo.icon, contentDescription = null) },
                        trailingContent = { Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, null) }
                    ) { Text(stringResource(demo.title)) }
                }
            }
        }
    }
}
