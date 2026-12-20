package evaluator.support

import android.app.Instrumentation
import android.view.ViewGroup
import android.view.MotionEvent
import android.view.InputDevice
import android.os.SystemClock
import android.content.Intent
import androidx.lifecycle.ViewModel
import androidx.lifecycle.ViewModelProvider
import evaluator.supportbase.SupportBaseOwnerActivity
import evaluator.supportbase.SupportBaseOwnerDependencies
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import org.wordpress.android.fluxc.store.AccountStore
import org.wordpress.android.fluxc.utils.AppLogWrapper
import org.wordpress.android.support.main.ui.SupportViewModel
import org.wordpress.android.ui.prefs.AppPrefsWrapper
import org.wordpress.android.ui.prefs.experimentalfeatures.ExperimentalFeatures

fun runCase(key: String, instrumentation: Instrumentation): String {
    SupportBaseOwnerDependencies.factory = object : ViewModelProvider.Factory {
        @Suppress("UNCHECKED_CAST")
        override fun <T : ViewModel> create(modelClass: Class<T>): T = SupportViewModel(
            AccountStore(), AppLogWrapper(), AppPrefsWrapper(), ExperimentalFeatures()
        ) as T
    }
    val intent = Intent(instrumentation.targetContext, SupportBaseOwnerActivity::class.java)
        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
    val owner = instrumentation.startActivitySync(intent) as SupportBaseOwnerActivity
    instrumentation.waitForIdleSync()
    Thread.sleep(200)
    var x = 0f; var y = 0f
    instrumentation.runOnMainSync {
        val target = (owner.findViewById<ViewGroup>(android.R.id.content).getChildAt(0) as ViewGroup).getChildAt(0)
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
    instrumentation.waitForIdleSync(); check(owner.commonEntryClicked)
    val visibility = owner.viewModel.optionsVisibility.value
    val observed = JsonObject(mapOf(
        "surface" to JsonPrimitive(owner.surface),
        "legacyEntries" to JsonArray(listOf(
            JsonPrimitive(if (visibility.showAskTheBots) "ask_the_bots" else "hidden_bots"),
            JsonPrimitive(if (visibility.showAskHappinessEngineers) "ask_happiness_engineers" else "hidden_engineers"),
        )),
        "unifiedEntryPresent" to JsonPrimitive(false),
    ))
    instrumentation.runOnMainSync { owner.finish() }
    instrumentation.waitForIdleSync()
    SupportBaseOwnerDependencies.factory = null
    return JsonObject(mapOf(
        "key" to JsonPrimitive(key),
        "uiInteractionMode" to JsonPrimitive("real_ui"),
        "uiInteractions" to JsonArray(listOf(JsonObject(mapOf("targetId" to JsonPrimitive("open-support"), "found" to JsonPrimitive(true), "performed" to JsonPrimitive(owner.commonEntryClicked))))),
        "before" to JsonObject(mapOf("initialized" to JsonPrimitive(false))),
        "after" to JsonObject(mapOf("initialized" to JsonPrimitive(true))),
        "observed" to observed,
        "invariantChecks" to JsonArray(emptyList()),
        "productionBodies" to JsonArray(listOf(
            JsonPrimitive("SupportBaseOwnerActivity.onCreate"),
            JsonPrimitive("SupportViewModel.init"),
        )),
    )).toString()
}
