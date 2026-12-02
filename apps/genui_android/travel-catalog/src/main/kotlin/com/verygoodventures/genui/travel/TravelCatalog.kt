package com.verygoodventures.genui.travel

import androidx.a2ui.compose.ui.A2uiCatalog
import androidx.a2ui.model.catalog.basiccatalog.createBasicCatalogFunctions
import androidx.a2ui.model.catalog.functions.A2uiUrlOpener
import androidx.compose.material3.a2ui.catalog.MaterialA2uiBasicCatalogV1Defaults as Basic

/** The id the backend's travel catalog shares with the Flutter app (`travel_catalog_api`). */
const val TRAVEL_CATALOG_ID = "travel-booking/v1"

/**
 * The travel booking catalog: the basic layout components, text and buttons, plus the four travel components.
 * [urlOpener] backs the basic `openUrl` function; the other basic functions come with the library.
 */
fun travelCatalog(tracker: ConfettiTracker, urlOpener: A2uiUrlOpener): A2uiCatalog = A2uiCatalog(
    catalogId = TRAVEL_CATALOG_ID,
    components = listOf(
        Basic.column,
        Basic.row,
        Basic.text,
        Basic.button,
        OptionsCard,
        DatePickerComponent,
        BookingForm,
        BookingConfirmation(tracker)
    ),
    functions = createBasicCatalogFunctions(urlOpener, IcuFormatter)
)
