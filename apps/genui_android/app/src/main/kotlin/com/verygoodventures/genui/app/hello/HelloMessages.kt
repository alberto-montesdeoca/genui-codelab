package com.verygoodventures.genui.app.hello

import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.jsonObject

private const val BASIC_CATALOG = "https://a2ui.org/specification/v0_9/catalogs/basic/catalog.json"

/** In an app these messages come from an agent; here they are hand-written (protocol v0.9). */
internal val helloMessages: List<JsonObject> = listOf(
    """{"version":"v0.9","createSurface":{"surfaceId":"hello","catalogId":"$BASIC_CATALOG"}}""",
    """{"version":"v0.9","updateDataModel":{"surfaceId":"hello","path":"/form","value":{"name":"","accepted":false}}}""",
    """
    {"version":"v0.9","updateComponents":{"surfaceId":"hello","components":[
      {"id":"root","component":"Column","children":["greeting","name","accepted","submit"]},
      {"id":"greeting","component":"Text","text":"Hello, A2UI!"},
      {"id":"name","component":"TextField","label":"Name","value":{"path":"/form/name"}},
      {"id":"accepted","component":"CheckBox","label":"I accept","value":{"path":"/form/accepted"}},
      {"id":"submit","component":"Button","child":"submit_label","variant":"primary","action":{"event":{
        "name":"submit","context":{"name":{"path":"/form/name"},"accepted":{"path":"/form/accepted"}}}}},
      {"id":"submit_label","component":"Text","text":"Submit"}
    ]}}
    """.trimIndent()
).map { Json.parseToJsonElement(it).jsonObject }
