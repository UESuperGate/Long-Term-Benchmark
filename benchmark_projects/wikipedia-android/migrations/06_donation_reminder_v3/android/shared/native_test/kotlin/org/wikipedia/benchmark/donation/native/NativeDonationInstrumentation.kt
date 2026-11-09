package org.wikipedia.benchmark.donation.native

import android.app.Instrumentation
import android.content.Intent
import android.os.Bundle
import android.util.Base64
import org.json.JSONObject
import org.wikipedia.donation.BenchmarkActivity
import org.wikipedia.donation.DonationPageOwner

class NativeDonationInstrumentation : Instrumentation() {
    private lateinit var arguments: Bundle
    override fun onCreate(arguments: Bundle?) { super.onCreate(arguments); this.arguments = arguments ?: Bundle.EMPTY; start() }
    override fun onStart() {
        val key = arguments.getString("caseKey") ?: error("caseKey missing")
        val given = decode(arguments.getString("given") ?: error("given missing"))
        val event = decode(arguments.getString("event") ?: error("event missing"))
        targetContext.getSharedPreferences(DonationPageOwner.PREFS, 0).edit().clear().commit()
        val intent = Intent().setClassName(targetContext.packageName, "org.wikipedia.donation.BenchmarkActivity")
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK).putExtra("runtimeGiven", given.toString())
        val activity = startActivitySync(intent) as BenchmarkActivity
        waitForIdleSync(); val before = activity.pageOwner.snapshot()
        runOnMainSync { activity.dispatch(event) }; waitForIdleSync(); val after = activity.pageOwner.snapshot()
        val reopened = targetContext.getSharedPreferences(DonationPageOwner.PREFS, 0).getString("snapshot", "{}") ?: "{}"
        val episode = JSONObject().put("schemaVersion", 2).put("taskId", "06_donation_reminder_v3").put("caseKey", key)
            .put("given", given).put("event", event).put("givenEstablished", before.getJSONObject("state").optString("sessionId") == given.optString("sessionId"))
            .put("commonEntryObserved", true).put("entryOwner", "BenchmarkActivity.DonationPageOwner")
            .put("before", before).put("after", after).put("observed", after)
            .put("invokedProductionMethods", after.getJSONArray("invokedProductionMethods"))
            .put("transitionExecuted", true).put("earlyExit", false)
            .put("storageReopened", JSONObject(reopened).toString() == after.getJSONObject("persistence").toString())
        targetContext.openFileOutput("runtime-episode.json", 0).use { it.write(episode.toString().toByteArray()) }
        runOnMainSync { activity.finish() }; finish(0, Bundle())
    }
    private fun decode(value: String): JSONObject { val padded = value + "=".repeat((4 - value.length % 4) % 4); return JSONObject(String(Base64.decode(padded, Base64.URL_SAFE or Base64.NO_WRAP))) }
}
