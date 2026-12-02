package com.verygoodventures.genui.travel

import androidx.a2ui.compose.runtime.A2uiComponentProperties
import androidx.a2ui.compose.runtime.A2uiComponentScope
import androidx.a2ui.compose.runtime.A2uiProperty
import androidx.a2ui.compose.ui.A2uiComponent
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.Button
import androidx.compose.material3.Card
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp

private const val DEFAULT_TRAVELERS = "1"

/** Passenger details plus a submit button. The fields start from the bound values and write every edit back. */
internal object BookingForm : A2uiComponent {
    private val title = A2uiProperty.dynamicString("title", required = true)
    private val submitLabel = A2uiProperty.dynamicString("submitLabel", required = true)
    private val nameProp = A2uiProperty.dynamicString("name", required = true)
    private val emailProp = A2uiProperty.dynamicString("email", required = true)
    private val travelersProp = A2uiProperty.dynamicString("travelers", required = true)
    private val action = A2uiProperty.action("action", required = true)
    private val weight = A2uiProperty.number("weight")

    override val name = "BookingForm"
    override val description = "The passenger form of a booking: name, email and number of travelers."
    override val properties = listOf(title, submitLabel, nameProp, emailProp, travelersProp, action, weight)

    @Composable
    override fun A2uiComponentScope.Content(properties: A2uiComponentProperties, modifier: Modifier) {
        // Initial values are read once: from then on the user's typing is the source of truth.
        val initialName = properties.bind(nameProp).orEmpty()
        val initialEmail = properties.bind(emailProp).orEmpty()
        val initialTravelers = properties.bind(travelersProp) ?: DEFAULT_TRAVELERS
        var nameText by remember { mutableStateOf(initialName) }
        var emailText by remember { mutableStateOf(initialEmail) }
        var travelersText by remember { mutableStateOf(initialTravelers) }
        val writeName = properties.bindUpdater(nameProp)
        val writeEmail = properties.bindUpdater(emailProp)
        val writeTravelers = properties.bindUpdater(travelersProp)
        val onSubmit = properties[action]

        Card(modifier.fillMaxWidth()) {
            Column(Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                Text(properties.bind(title).orEmpty(), style = MaterialTheme.typography.titleMedium)
                OutlinedTextField(
                    value = nameText,
                    onValueChange = {
                        nameText = it
                        writeName?.invoke(it)
                    },
                    label = { Text(stringResource(R.string.travel_full_name)) },
                    modifier = Modifier.fillMaxWidth()
                )
                OutlinedTextField(
                    value = emailText,
                    onValueChange = {
                        emailText = it
                        writeEmail?.invoke(it)
                    },
                    label = { Text(stringResource(R.string.travel_email)) },
                    keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Email),
                    modifier = Modifier.fillMaxWidth()
                )
                OutlinedTextField(
                    value = travelersText,
                    onValueChange = {
                        travelersText = it
                        writeTravelers?.invoke(it)
                    },
                    label = { Text(stringResource(R.string.travel_travelers)) },
                    keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                    modifier = Modifier.fillMaxWidth()
                )
                Button(
                    onClick = { onSubmit?.let { dispatchAction(it) } },
                    enabled = isValid(nameText, emailText, travelersText),
                    modifier = Modifier.fillMaxWidth()
                ) { Text(properties.bind(submitLabel).orEmpty()) }
            }
        }
    }
}

/** The name is not blank, the email has an `@`, and the travelers are a whole number above zero. */
internal fun isValid(name: String, email: String, travelers: String): Boolean =
    name.isNotBlank() && '@' in email && (travelers.toIntOrNull() ?: 0) > 0
