package com.verygoodventures.genui.travel

import androidx.a2ui.compose.runtime.A2uiComponentProperties
import androidx.a2ui.compose.runtime.A2uiComponentScope
import androidx.a2ui.compose.runtime.A2uiProperty
import androidx.a2ui.compose.ui.A2uiComponent
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.DateRange
import androidx.compose.material3.DatePicker
import androidx.compose.material3.DatePickerDialog
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.SelectableDates
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.rememberDatePickerState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Locale
import java.util.TimeZone

/** A date field that opens a calendar. Writes `YYYY-MM-DD` to `value`, then dispatches `action`. */
internal object DatePickerComponent : A2uiComponent {
    private val label = A2uiProperty.dynamicString("label", required = true)
    private val value = A2uiProperty.dynamicString("value", required = true)
    private val min = A2uiProperty.string("min")
    private val max = A2uiProperty.string("max")
    private val action = A2uiProperty.action("action")
    private val weight = A2uiProperty.number("weight")

    override val name = "DatePicker"
    override val description = "A date field that opens a calendar."
    override val properties = listOf(label, value, min, max, action, weight)

    @OptIn(ExperimentalMaterial3Api::class)
    @Composable
    override fun A2uiComponentScope.Content(properties: A2uiComponentProperties, modifier: Modifier) {
        val current = properties.bind(value).orEmpty()
        val write = properties.bindUpdater(value)
        val onPick = properties[action]
        val range = dateRange(properties[min], properties[max], today = System.currentTimeMillis())
        var open by remember { mutableStateOf(false) }

        // The text field takes the touches itself, so a transparent box on top opens the calendar.
        Box(modifier.fillMaxWidth()) {
            OutlinedTextField(
                value = current.ifEmpty { stringResource(R.string.travel_select_date) },
                onValueChange = {},
                readOnly = true,
                enabled = write != null,
                label = { Text(properties.bind(label).orEmpty()) },
                trailingIcon = { Icon(Icons.Filled.DateRange, contentDescription = null) },
                modifier = Modifier.fillMaxWidth()
            )
            Box(Modifier.matchParentSize().clickable(enabled = write != null) { open = true })
        }
        if (open) {
            val state = rememberDatePickerState(
                initialSelectedDateMillis = parseIsoDate(current)?.coerceIn(range) ?: range.coerceToToday(),
                selectableDates = range.selectable()
            )
            DatePickerDialog(
                onDismissRequest = { open = false },
                confirmButton = {
                    TextButton(
                        onClick = {
                            open = false
                            state.selectedDateMillis?.let {
                                write?.invoke(formatIsoDate(it))
                                onPick?.let { dispatchAction(it) }
                            }
                        }
                    ) { Text(stringResource(R.string.travel_ok)) }
                },
                dismissButton = {
                    TextButton(onClick = { open = false }) { Text(stringResource(R.string.travel_cancel)) }
                }
            ) { DatePicker(state) }
        }
    }
}

private const val YEARS_BACK = 1
private const val YEARS_AHEAD = 3

/** The selectable days, as UTC milliseconds at midnight: [min]..[max] when both make sense, else today −1y..+3y. */
internal fun dateRange(min: String?, max: String?, today: Long): LongRange {
    val first = parseIsoDate(min.orEmpty())
    val last = parseIsoDate(max.orEmpty())
    return if (first != null && last != null && first > last) {
        defaultRange(today)
    } else {
        val default = defaultRange(today)
        (first ?: default.first)..(last ?: default.last)
    }.let { if (it.isEmpty()) defaultRange(today) else it }
}

private fun defaultRange(today: Long): LongRange {
    fun shiftedYears(years: Int) = Calendar.getInstance(UTC).apply {
        timeInMillis = today
        add(Calendar.YEAR, years)
        startOfDay()
    }.timeInMillis
    return shiftedYears(-YEARS_BACK)..shiftedYears(YEARS_AHEAD)
}

private fun Calendar.startOfDay() {
    set(Calendar.HOUR_OF_DAY, 0)
    set(Calendar.MINUTE, 0)
    set(Calendar.SECOND, 0)
    set(Calendar.MILLISECOND, 0)
}

private fun LongRange.coerceToToday(): Long = Calendar.getInstance(UTC).apply {
    startOfDay()
}.timeInMillis.coerceIn(this)

@OptIn(ExperimentalMaterial3Api::class)
private fun LongRange.selectable() = object : SelectableDates {
    override fun isSelectableDate(utcTimeMillis: Long) = utcTimeMillis in this@selectable
}

private val UTC: TimeZone = TimeZone.getTimeZone("UTC")

private fun isoFormat() = SimpleDateFormat("yyyy-MM-dd", Locale.US).apply {
    timeZone = UTC
    isLenient = false
}

/** `YYYY-MM-DD` as UTC milliseconds, or null when it is not a valid date. */
internal fun parseIsoDate(text: String): Long? = runCatching { isoFormat().parse(text)?.time }
    .getOrNull()
    ?.takeIf { text.length == ISO_DATE_LENGTH }

internal fun formatIsoDate(utcMillis: Long): String = isoFormat().format(utcMillis)

private const val ISO_DATE_LENGTH = 10
