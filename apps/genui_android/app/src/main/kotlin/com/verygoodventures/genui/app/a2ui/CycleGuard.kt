package com.verygoodventures.genui.app.a2ui

import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.contentOrNull

/**
 * The renderer overflows the stack on a component that contains itself, so a cycle must never reach it. The
 * guard keeps the component graph of every surface and rejects an `updateComponents` that would close one.
 */
internal class CycleGuard {
    private val graphs = mutableMapOf<String, MutableMap<String, List<String>>>()

    /** Returns the id of a component on a cycle if [message] would create one; otherwise records it. */
    fun check(message: JsonObject): String? {
        (message["deleteSurface"] as? JsonObject)?.get("surfaceId")?.string()?.let { graphs.remove(it) }
        val update = message["updateComponents"] as? JsonObject ?: return null
        val surface = update["surfaceId"]?.string() ?: return null
        val components = (update["components"] as? JsonArray).orEmpty().mapNotNull { it as? JsonObject }
        val merged = graphs[surface].orEmpty().toMutableMap()
        for (component in components) {
            val id = component["id"]?.string() ?: continue
            merged[id] = references(component)
        }
        findCycle(merged)?.let { return it }
        graphs[surface] = merged
        return null
    }

    private fun findCycle(graph: Map<String, List<String>>): String? {
        val done = mutableSetOf<String>()
        val path = mutableSetOf<String>()

        fun visit(id: String): String? {
            if (id in path) return id
            if (id in done) return null
            path += id
            for (child in graph[id].orEmpty()) visit(child)?.let { return it }
            path -= id
            done += id
            return null
        }
        return graph.keys.firstNotNullOfOrNull(::visit)
    }

    // `child`, `children`, `trigger` and `content` name other components; so does `child` of each tab.
    private fun references(component: JsonObject): List<String> = buildList {
        for (key in listOf("child", "trigger", "content")) component[key]?.string()?.let(::add)
        when (val children = component["children"]) {
            is JsonArray -> children.forEach { it.string()?.let(::add) }
            is JsonObject -> children["componentId"]?.string()?.let(::add)
            else -> Unit
        }
        (component["tabs"] as? JsonArray)?.forEach { tab -> (tab as? JsonObject)?.get("child")?.string()?.let(::add) }
    }

    private fun JsonElement.string(): String? = (this as? JsonPrimitive)?.takeIf { it.isString }?.contentOrNull
}
