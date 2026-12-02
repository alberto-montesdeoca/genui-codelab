package com.verygoodventures.genui.app.navigation

import androidx.navigation3.runtime.NavKey
import kotlinx.serialization.Serializable

@Serializable
data object DemoSelector : NavKey

@Serializable
data object HelloA2ui : NavKey

@Serializable
data object Canvas : NavKey

@Serializable
data object Chat : NavKey

@Serializable
data object TravelBooking : NavKey
