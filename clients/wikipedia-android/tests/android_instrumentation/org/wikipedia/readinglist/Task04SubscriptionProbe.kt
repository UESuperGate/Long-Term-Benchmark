package org.wikipedia.readinglist

import android.content.Intent
import android.os.SystemClock
import android.widget.EditText
import androidx.fragment.app.Fragment
import androidx.fragment.app.FragmentManager
import androidx.lifecycle.ViewModelProvider
import androidx.lifecycle.ViewModelStore
import androidx.lifecycle.ViewModelStoreOwner
import androidx.test.core.app.ActivityScenario
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import androidx.test.uiautomator.By
import androidx.test.uiautomator.UiDevice
import androidx.test.uiautomator.Until
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.cancel
import kotlinx.coroutines.flow.collect
import kotlinx.coroutines.launch
import org.json.JSONArray
import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.wikipedia.main.MainActivity
import java.io.File
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import java.util.concurrent.ScheduledThreadPoolExecutor
import java.util.concurrent.atomic.AtomicReference

/**
 * Source-contract measurements on the complete pinned product, separately from
 * the 14 canonical case verdicts. The caller must first populate real Room by
 * the normal product UI and keep both APKs within its single device-lock round.
 * No database/Persistence/clock/dispatcher substitution is used here.
 */
@RunWith(AndroidJUnit4::class)
class Task04SubscriptionProbe {
    private val instrumentation = InstrumentationRegistry.getInstrumentation()
    private val query = "NoSuchSavedSubscriptionProbe1797432600"
    // Read-only observer; production Room/Flow/main dispatchers are untouched.
    private val observer = ScheduledThreadPoolExecutor(1).apply { prestartCoreThread() }

    private fun <T> main(block: () -> T): T {
        val result = AtomicReference<Result<T>>()
        instrumentation.runOnMainSync { result.set(runCatching(block)) }
        return result.get().getOrThrow()
    }

    private fun readingLists(manager: FragmentManager): ReadingListsFragment? {
        for (fragment: Fragment in manager.fragments) {
            if (fragment is ReadingListsFragment) return fragment
            readingLists(fragment.childFragmentManager)?.let { return it }
        }
        return null
    }

    private fun rows(model: ReadingListsViewModel): List<String> = rows(model.uiState.value)

    private fun rows(state: ReadingListsUiState): List<String> =
        state.rows.map { row ->
            when (row) {
                is ReadingListRow.PageRow -> "page:${row.page.lang}:${row.page.apiTitle}"
                is ReadingListRow.ListRow -> "list:${row.list.id}:${row.list.title}"
            }
        }

    private fun awaitCondition(message: String, condition: () -> Boolean) {
        val deadline = SystemClock.elapsedRealtime() + 15000
        while (!condition()) {
            assertTrue(message, SystemClock.elapsedRealtime() < deadline)
            SystemClock.sleep(10)
        }
    }

    private fun scheduleSample(model: ReadingListsViewModel, started: Long): Pair<CountDownLatch, AtomicReference<JSONObject>> {
        val latch = CountDownLatch(1)
        val result = AtomicReference<JSONObject>()
        // Called in the same real main-thread mutation as setText/first collect.
        // Sample the thread-safe StateFlow value on an independent observer so
        // UI frame work cannot enqueue the observation behind the debounce.
        val delay = (started + 50 - SystemClock.elapsedRealtime()).coerceAtLeast(0)
        observer.schedule({
            try {
                val state = model.uiState.value
                val observedAt = SystemClock.elapsedRealtime()
                result.set(JSONObject().put("elapsedMillis", observedAt - started)
                    .put("rows", JSONArray(rows(state)))
                    .put("searchQuery", state.searchQuery ?: JSONObject.NULL)
                    .put("observer", "independent-read-only-StateFlow-snapshot"))
            } finally {
                latch.countDown()
            }
        }, delay, TimeUnit.MILLISECONDS)
        return Pair(latch, result)
    }

    private fun awaitSample(pending: Pair<CountDownLatch, AtomicReference<JSONObject>>): JSONObject {
        assertTrue("Sampling observer did not run", pending.first.await(10, TimeUnit.SECONDS))
        return checkNotNull(pending.second.get())
    }

    @Test
    fun measureActualWarmUiAndColdFirstSubscription() {
        val context = instrumentation.targetContext
        val report = JSONObject()
            .put("kind", "complete-product-subscription-source-contract-probe")
            .put("canonicalCaseVerdict", false)
            .put("historicalAcceptanceChanged", false)
            .put("fullClientParity", false)
            .put("clockOrDispatcherSubstituted", false)
            .put("databaseSeededByThisProbe", false)
            .put("passed", false)
        var scenario: ActivityScenario<MainActivity>? = null
        var scope: CoroutineScope? = null
        var collector: Job? = null
        var coldStore: ViewModelStore? = null
        try {
            scenario = ActivityScenario.launch(
                Intent(context, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            )
            val activity = AtomicReference<MainActivity>()
            scenario.onActivity { activity.set(it) }
            val device = UiDevice.getInstance(instrumentation)
            val saved = device.wait(Until.findObject(By.res(context.packageName, "nav_tab_reading_lists")), 15000)
            checkNotNull(saved) { "The real product navigation was not available" }.click()
            val all = device.wait(Until.findObject(By.text("All articles")), 10000)
            checkNotNull(all) { "The final Saved UI was not available" }.click()
            val modelReference = AtomicReference<ReadingListsViewModel>()
            awaitCondition("Actual Saved fragment was not mounted") {
                main {
                    val fragment = readingLists(activity.get().supportFragmentManager)
                    if (fragment == null) false else {
                        modelReference.set(ViewModelProvider(fragment)[ReadingListsViewModel::class.java])
                        true
                    }
                }
            }
            val actual = modelReference.get()
            awaitCondition("UI-seeded Room rows never reached the actual fragment collector") {
                main { !actual.uiState.value.isLoading && rows(actual).any { it.startsWith("page:") } }
            }
            val before = main { rows(actual) }
            val search = device.wait(Until.findObject(By.res(context.packageName, "menu_search_lists")), 10000)
            checkNotNull(search) { "Actual Saved search menu was unavailable" }.click()
            var warmPending: Pair<CountDownLatch, AtomicReference<JSONObject>>? = null
            main {
                val field = activity.get().findViewById<EditText>(androidx.appcompat.R.id.search_src_text)
                checkNotNull(field) { "Actual Saved search widget was unavailable" }
                val at = SystemClock.elapsedRealtime()
                field.setText(query) // invokes the real SearchView text listener
                assertEquals(query, field.text.toString())
                report.put("warmImmediateRows", JSONArray(rows(actual)))
                report.put("warmImmediateElapsedMillis", SystemClock.elapsedRealtime() - at)
                warmPending = scheduleSample(actual, at)
            }
            val warm = awaitSample(checkNotNull(warmPending))
            report.put("warmSource", "actual visible Saved fragment ViewModel/Room/UI collector")
                .put("warmBeforeRows", JSONArray(before)).put("warmSample", warm)
            assertTrue("The 50ms sample missed the real 150ms window", warm.getLong("elapsedMillis") < 150)
            assertEquals(JSONArray(before).toString(), warm.getJSONArray("rows").toString())
            awaitCondition("Real debounced search did not eventually emit") {
                main { actual.uiState.value.searchQuery == query && rows(actual).isEmpty() }
            }
            main {
                activity.get().findViewById<EditText>(androidx.appcompat.R.id.search_src_text).setText("")
            }
            awaitCondition("Clearing the actual search did not restore Room rows") { main { rows(actual) == before } }

            // A distinct actual production ViewModel makes the *first*
            // subscription boundary explicit. This is not mislabelled as the
            // already-warm visible fragment's state or a canonical UI case.
            val cold = main {
                val owner = object : ViewModelStoreOwner { override val viewModelStore = ViewModelStore() }
                coldStore = owner.viewModelStore
                ViewModelProvider(owner, ViewModelProvider.NewInstanceFactory())[ReadingListsViewModel::class.java]
            }
            var coldPending: Pair<CountDownLatch, AtomicReference<JSONObject>>? = null
            main {
                cold.setSearchQuery(query)
                scope = CoroutineScope(Dispatchers.Main.immediate)
                val at = SystemClock.elapsedRealtime()
                collector = scope!!.launch { cold.uiState.collect { } }
                report.put("coldImmediateRows", JSONArray(rows(cold)))
                report.put("coldImmediateElapsedMillis", SystemClock.elapsedRealtime() - at)
                coldPending = scheduleSample(cold, at)
            }
            val coldSample = awaitSample(checkNotNull(coldPending))
            report.put("coldSource", "distinct real production ViewModel, query set before first real collector")
                .put("coldSample", coldSample)
            assertTrue("The cold sample missed the real debounce window", coldSample.getLong("elapsedMillis") < 150)
            assertEquals(0, coldSample.getJSONArray("rows").length())
            awaitCondition("Cold real Room/debounce pipeline did not complete its first emission") {
                main { !cold.uiState.value.isLoading && cold.uiState.value.searchQuery == query }
            }
            assertFalse(main { cold.uiState.value.isLoading })
            report.put("passed", true)
        } catch (error: Throwable) {
            report.put("errorType", error.javaClass.name).put("error", error.message)
            throw error
        } finally {
            observer.shutdownNow()
            main { collector?.cancel(); scope?.cancel(); coldStore?.clear() }
            scenario?.close()
            File(context.filesDir, "task04-subscription-observation.json").writeText(report.toString(2))
        }
    }
}
