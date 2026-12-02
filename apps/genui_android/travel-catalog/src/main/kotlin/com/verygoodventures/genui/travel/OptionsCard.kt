package com.verygoodventures.genui.travel

import androidx.a2ui.compose.runtime.A2uiComponentProperties
import androidx.a2ui.compose.runtime.A2uiComponentScope
import androidx.a2ui.compose.runtime.A2uiProperty
import androidx.a2ui.compose.ui.A2uiComponent
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.material3.Card
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.RadioButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.unit.dp

/** Pick one of several options (flights, hotels...). Writes `selected`, then dispatches `action`. */
internal object OptionsCard : A2uiComponent {
    private val title = A2uiProperty.dynamicString("title", required = true)
    private val itemValue = A2uiProperty.string("value", required = true)
    private val itemTitle = A2uiProperty.string("title", required = true)
    private val itemSubtitle = A2uiProperty.string("subtitle")
    private val itemPrice = A2uiProperty.string("price", required = true)
    private val options = A2uiProperty.nestedList(
        "options",
        properties = listOf(itemValue, itemTitle, itemSubtitle, itemPrice),
        required = true,
        minItems = 1
    )
    private val selected = A2uiProperty.dynamicString("selected", required = true)
    private val action = A2uiProperty.action("action")
    private val weight = A2uiProperty.number("weight")

    override val name = "OptionsCard"
    override val description = "A card that lists options and lets the user pick one."
    override val properties = listOf(title, options, selected, action, weight)

    @Composable
    override fun A2uiComponentScope.Content(properties: A2uiComponentProperties, modifier: Modifier) {
        val current = properties.bind(selected).orEmpty()
        val write = properties.bindUpdater(selected)
        val onPick = properties[action]
        Card(modifier.fillMaxWidth()) {
            Column(Modifier.padding(vertical = 12.dp).selectableGroup()) {
                Text(
                    properties.bind(title).orEmpty(),
                    Modifier.padding(horizontal = 16.dp),
                    style = MaterialTheme.typography.titleMedium
                )
                for (item in properties[options].orEmpty()) {
                    val value = item[itemValue].orEmpty()
                    Row(
                        Modifier
                            .fillMaxWidth()
                            .selectable(
                                selected = value == current,
                                enabled = write != null,
                                role = Role.RadioButton,
                                onClick = {
                                    write?.invoke(value)
                                    onPick?.let { dispatchAction(it) }
                                }
                            )
                            .padding(horizontal = 16.dp, vertical = 8.dp),
                        horizontalArrangement = Arrangement.spacedBy(12.dp),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        RadioButton(selected = value == current, onClick = null)
                        Column(Modifier.weight(1f)) {
                            Text(item[itemTitle].orEmpty())
                            item[itemSubtitle]?.takeIf { it.isNotEmpty() }?.let {
                                Text(it, style = MaterialTheme.typography.bodySmall)
                            }
                        }
                        Text(item[itemPrice].orEmpty(), style = MaterialTheme.typography.titleSmall)
                    }
                }
            }
        }
    }
}
