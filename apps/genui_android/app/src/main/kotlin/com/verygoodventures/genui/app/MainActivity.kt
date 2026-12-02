package com.verygoodventures.genui.app

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import com.verygoodventures.genui.app.a2ui.UrlOpener
import com.verygoodventures.genui.app.navigation.AppNavDisplay
import com.verygoodventures.genui.app.ui.theme.GenUiTheme
import dagger.hilt.android.AndroidEntryPoint
import javax.inject.Inject

@AndroidEntryPoint
class MainActivity : ComponentActivity() {
    @Inject
    lateinit var urlOpener: UrlOpener

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        setContent {
            GenUiTheme {
                AppNavDisplay(urlOpener)
            }
        }
    }
}
