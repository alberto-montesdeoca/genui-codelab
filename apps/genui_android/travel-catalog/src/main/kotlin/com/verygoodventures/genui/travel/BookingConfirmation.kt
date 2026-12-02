package com.verygoodventures.genui.travel

import android.provider.Settings
import androidx.a2ui.compose.runtime.A2uiComponentProperties
import androidx.a2ui.compose.runtime.A2uiComponentScope
import androidx.a2ui.compose.runtime.A2uiProperty
import androidx.a2ui.compose.ui.A2uiComponent
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.material3.Card
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.dp
import java.util.concurrent.TimeUnit
import nl.dionsegijn.konfetti.compose.KonfettiView
import nl.dionsegijn.konfetti.core.Party
import nl.dionsegijn.konfetti.core.Position
import nl.dionsegijn.konfetti.core.emitter.Emitter

internal const val CONFETTI_TAG = "confetti"
private const val CONFETTI_SECONDS = 3L
private const val PARTICLES_PER_SECOND = 20

/** The final card of a booking. It throws confetti the first time this confirmation shows, unless animations are off. */
internal class BookingConfirmation(private val tracker: ConfettiTracker) : A2uiComponent {
    private val title = A2uiProperty.dynamicString("title", required = true)
    private val details = A2uiProperty.stringList("details", required = true)
    private val reference = A2uiProperty.dynamicString("reference")
    private val weight = A2uiProperty.number("weight")

    override val name = "BookingConfirmation"
    override val description = "The card shown when a booking is done."
    override val properties = listOf(title, details, reference, weight)

    @Composable
    override fun A2uiComponentScope.Content(properties: A2uiComponentProperties, modifier: Modifier) {
        val scope = this
        val context = LocalContext.current
        val titleText = properties.bind(title).orEmpty()
        val lines = properties[details].orEmpty()
        val reference = properties.bind(reference).orEmpty()
        val surfaceKey = LocalConfettiKey.current
        // The same confirmation in the same surface keeps its key through recompositions and rotations.
        val key: Any = if (surfaceKey == null) scope else listOf(surfaceKey, titleText, lines, reference)
        val celebrate = remember(key) {
            // Ask first: the tracker must see every confirmation, even when animations are off.
            tracker.firstShow(key) && animationsOn(context.contentResolver)
        }
        Box(modifier.fillMaxWidth()) {
            Card(Modifier.fillMaxWidth()) {
                Column(Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                    Row(
                        horizontalArrangement = Arrangement.spacedBy(8.dp),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Icon(
                            Icons.Filled.CheckCircle,
                            contentDescription = null,
                            tint = MaterialTheme.colorScheme.primary
                        )
                        Text(titleText, style = MaterialTheme.typography.titleMedium)
                    }
                    for (line in lines) Text(line)
                    if (reference.isNotEmpty()) {
                        Text(
                            stringResource(R.string.travel_reference, reference),
                            Modifier.padding(top = 8.dp),
                            style = MaterialTheme.typography.labelLarge
                        )
                    }
                }
            }
            if (celebrate) KonfettiView(Modifier.matchParentSize().testTag(CONFETTI_TAG), parties = listOf(confetti()))
        }
    }

    private fun animationsOn(resolver: android.content.ContentResolver): Boolean =
        Settings.Global.getFloat(resolver, Settings.Global.ANIMATOR_DURATION_SCALE, 1f) != 0f

    private fun confetti() = Party(
        speed = 0f,
        maxSpeed = 30f,
        damping = 0.9f,
        spread = 360,
        position = Position.Relative(0.5, 0.0),
        emitter = Emitter(duration = CONFETTI_SECONDS, TimeUnit.SECONDS).perSecond(PARTICLES_PER_SECOND)
    )
}
