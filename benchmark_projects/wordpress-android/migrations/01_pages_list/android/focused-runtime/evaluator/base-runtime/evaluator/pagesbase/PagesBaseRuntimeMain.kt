package evaluator.pages

import android.app.Instrumentation
import android.view.View
import android.view.ViewGroup
import android.view.MotionEvent
import android.view.InputDevice
import android.os.SystemClock
import android.content.Intent
import evaluator.pagesbase.PagesBaseOwnerActivity
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonNull
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive

fun runCase(key: String, instrumentation: Instrumentation): String {
    val intent = Intent(instrumentation.targetContext, PagesBaseOwnerActivity::class.java)
        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
    val owner = instrumentation.startActivitySync(intent) as PagesBaseOwnerActivity
    val before = mapOf("surface" to owner.surface, "ownerClass" to owner.javaClass.name)
    instrumentation.waitForIdleSync()
    Thread.sleep(200)
    var x = 0f; var y = 0f
    instrumentation.runOnMainSync {
        val root = owner.findViewById<ViewGroup>(android.R.id.content)
        val target = ((root.getChildAt(0) as ViewGroup).getChildAt(0))
        check(target.isShown && target.isEnabled)
        val xy = IntArray(2); target.getLocationOnScreen(xy)
        x = xy[0] + target.width / 2f; y = xy[1] + target.height / 2f
    }
    val now = SystemClock.uptimeMillis()
    for (action in listOf(MotionEvent.ACTION_DOWN, MotionEvent.ACTION_UP)) {
        val event = MotionEvent.obtain(now, SystemClock.uptimeMillis(), action, x, y, 0)
        event.source = InputDevice.SOURCE_TOUCHSCREEN
        check(instrumentation.uiAutomation.injectInputEvent(event, true)); event.recycle()
    }
    instrumentation.waitForIdleSync()
    check(owner.commonEntryClicked)
    val after = mapOf(
        "surface" to owner.surface,
        "legacyContentView" to owner.legacyContentView,
    )
    instrumentation.runOnMainSync { owner.finish() }
    return JsonObject(mapOf(
        "key" to JsonPrimitive(key),
        "uiInteractionMode" to JsonPrimitive("real_ui"),
        "uiInteractions" to json(listOf(mapOf("targetId" to "open-pages", "found" to true, "performed" to owner.commonEntryClicked))),
        "before" to json(before),
        "after" to json(after),
        "observed" to json(after),
        "invariantChecks" to JsonArray(emptyList()),
        "productionBodies" to JsonArray(listOf(
            JsonPrimitive("PagesBaseOwnerActivity.onCreate"),
            JsonPrimitive("PagesActivity.onCreate"),
            JsonPrimitive("PagesActivity.onNewIntent"),
        )),
    )).toString()
}

private fun json(value: Any?): JsonElement = when (value) {
    null -> JsonNull
    is String -> JsonPrimitive(value)
    is Boolean -> JsonPrimitive(value)
    is Number -> JsonPrimitive(value)
    is Map<*, *> -> JsonObject(value.entries.associate { it.key.toString() to json(it.value) })
    is Iterable<*> -> JsonArray(value.map(::json))
    else -> JsonPrimitive(value.toString())
}
