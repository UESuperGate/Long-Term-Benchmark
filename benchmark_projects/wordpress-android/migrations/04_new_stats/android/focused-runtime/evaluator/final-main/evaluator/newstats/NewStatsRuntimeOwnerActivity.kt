package evaluator.newstats

import android.os.Bundle
import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextView
import androidx.lifecycle.lifecycleScope
import kotlinx.coroutines.Job
import kotlinx.coroutines.launch
import org.wordpress.android.ui.newstats.StatsPeriod
import org.wordpress.android.ui.newstats.viewsstats.StatsMetric
import org.wordpress.android.ui.newstats.viewsstats.ViewsStatsCardUiState
import org.wordpress.android.ui.newstats.viewsstats.ChartUiState
import org.wordpress.android.ui.newstats.locations.LocationType
import androidx.activity.ComponentActivity
import androidx.lifecycle.SavedStateHandle
import kotlinx.coroutines.Dispatchers
import org.wordpress.android.fluxc.model.SiteModel
import org.wordpress.android.fluxc.store.AccountStore
import org.wordpress.android.fluxc.utils.AppLogWrapper
import org.wordpress.android.ui.mysite.SelectedSiteRepository
import org.wordpress.android.ui.newstats.analytics.NewStatsTracker
import org.wordpress.android.ui.newstats.datasource.CountryViewsDataResult
import org.wordpress.android.ui.newstats.datasource.RegionViewsDataResult
import org.wordpress.android.ui.newstats.datasource.StatsDataSource
import org.wordpress.android.ui.newstats.datasource.StatsErrorType
import org.wordpress.android.ui.newstats.datasource.StatsVisitsDataResult
import org.wordpress.android.ui.newstats.locations.LocationsViewModel
import org.wordpress.android.ui.newstats.repository.StatsCardsConfigurationRepository
import org.wordpress.android.ui.newstats.repository.StatsRepository
import org.wordpress.android.ui.newstats.repository.StatsResultCache
import org.wordpress.android.ui.newstats.viewsstats.ViewsStatsViewModel
import org.wordpress.android.viewmodel.ResourceProvider
import java.lang.reflect.Proxy
import java.time.Clock
import java.time.Instant
import java.time.ZoneOffset
import java.util.ArrayDeque
import java.util.concurrent.CountDownLatch

data class VisitReply(
    val result: StatsVisitsDataResult,
    val gate: CountDownLatch? = null,
    val endDate: String? = null
)

class NewStatsRuntimeOwnerActivity : ComponentActivity() {
    val selectedSiteRepository = SelectedSiteRepository(SiteModel(siteId = 123))
    val accountStore = AccountStore("token")
    val resourceProvider = ResourceProvider()
    val tracker = NewStatsTracker()
    lateinit var cache: StatsResultCache
    lateinit var configuration: StatsCardsConfigurationRepository
    lateinit var repository: StatsRepository
    val visitsCalls = mutableListOf<Map<String, Any?>>()
    val countryCalls = mutableListOf<Map<String, Any?>>()
    val regionCalls = mutableListOf<Map<String, Any?>>()
    val visitsQueue = ArrayDeque<VisitReply>()
    val countryQueue = ArrayDeque<CountryViewsDataResult>()
    val regionQueue = ArrayDeque<RegionViewsDataResult>()

    companion object { @Volatile var current: NewStatsRuntimeOwnerActivity? = null }
    private var clockInstant = "2024-01-16T12:00:00Z"
    private var views: ViewsStatsViewModel? = null
    private var locations: LocationsViewModel? = null
    private var renderJob: Job? = null
    private lateinit var content: LinearLayout
    private lateinit var summary: TextView
    private lateinit var buckets: LinearLayout
    val callbacks = mutableListOf<String>()

    private fun dp(value: Int) = (value * resources.displayMetrics.density).toInt()
    private fun button(row: LinearLayout, id: String, label: String, action: () -> Unit) {
        row.addView(Button(this).apply {
            tag = id; text = label; textSize = 11f
            setOnClickListener { callbacks += id; action() }
        }, LinearLayout.LayoutParams(0, dp(48), 1f))
    }
    private fun row(): LinearLayout = LinearLayout(this).also { content.addView(it) }
    private fun mount() {
        content = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL; setPadding(dp(8), dp(36), dp(8), dp(12)) }
        summary = TextView(this).apply { text = "Site statistics"; textSize = 16f }
        content.addView(summary, LinearLayout.LayoutParams(-1, dp(72)))
        val metrics = row()
        StatsMetric.entries.forEach { metric -> button(metrics, "metric-${metric.storageKey}", metric.storageKey) { views?.onMetricSelected(metric) } }
        val periods = row()
        listOf(StatsPeriod.Today, StatsPeriod.Last7Days, StatsPeriod.Last30Days).forEach { period ->
            button(periods, "period-${period.toTypeString()}", period.toTypeString()) {
                views?.onPeriodChanged(period); views?.loadDataIfNeeded()
            }
        }
        buckets = row()
        val navigation = row()
        button(navigation, "navigateBackward", "Previous") { views?.onNavigatePrevious() }
        button(navigation, "drillIntoSelectedBucket", "Open selected day") { views?.onDrillIntoSelectedBar() }
        button(navigation, "navigateForwardAfterRestore", "Next") { views?.onNavigateNext() }
        val refresh = row()
        button(refresh, "pullToRefresh", "Refresh all") { cache.clear(); views?.refresh() }
        button(refresh, "retryBackgroundRevalidation", "Refresh chart") { views?.refresh() }
        button(refresh, "retryLoad", "Retry") { views?.onRetry() }
        val geography = row()
        button(geography, "location-countries", "Countries") { locations?.onLocationTypeChanged(LocationType.COUNTRIES) }
        button(geography, "location-regions", "Regions") { locations?.onLocationTypeChanged(LocationType.REGIONS) }
        setContentView(content)
    }
    private fun render(state: ViewsStatsCardUiState) {
        val loaded = (state as? ViewsStatsCardUiState.Content)?.chart as? ChartUiState.Loaded
        summary.text = "${views?.selectedPeriod?.value} | ${views?.effectivePeriod?.value}\n" +
            if (loaded == null) state.toString() else "Total ${loaded.currentPeriodTotal}; previous ${loaded.previousPeriodTotal}"
        summary.maxLines = 4
        buckets.removeAllViews()
        loaded?.chartData?.currentPeriod?.forEachIndexed { index, point ->
            button(buckets, "bucket-$index", "${point.label}: ${point.value}") { views?.onBarTapped(index) }
        }
    }
    override fun onSaveInstanceState(outState: Bundle) {
        outState.putString("clock", clockInstant)
        super.onSaveInstanceState(outState)
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        actionBar?.hide()
        reset(savedInstanceState?.getString("clock") ?: clockInstant, savedInstanceState == null)
        mount()
        current = this
    }

    fun reset(instant: String, clearConfiguration: Boolean = true) {
        clockInstant = instant
        visitsCalls.clear(); countryCalls.clear(); regionCalls.clear()
        visitsQueue.clear(); countryQueue.clear(); regionQueue.clear()
        cache = StatsResultCache()
        configuration = StatsCardsConfigurationRepository(this)
        if (clearConfiguration) configuration.clear()
        val dataSource = Proxy.newProxyInstance(
            StatsDataSource::class.java.classLoader,
            arrayOf(StatsDataSource::class.java)
        ) { proxy, method, arguments ->
            if (method.declaringClass == Any::class.java) {
                return@newProxyInstance when (method.name) {
                    "toString" -> "ControlledStatsDataSource"
                    "hashCode" -> System.identityHashCode(proxy)
                    "equals" -> proxy === arguments?.firstOrNull()
                    else -> null
                }
            }
            val args = arguments.orEmpty()
            when (method.name) {
                "fetchStatsVisits" -> {
                    val reply = synchronized(visitsQueue) {
                        visitsCalls += mapOf(
                            "siteId" to args[0], "unit" to args[1].toString(), "quantity" to args[2],
                            "endDate" to args[3], "startDate" to args[4]
                        )
                        val endDate = args[3] as String
                        visitsQueue.firstOrNull { it.endDate == endDate }?.also { visitsQueue.remove(it) }
                            ?: visitsQueue.firstOrNull { it.endDate == null }?.also { visitsQueue.remove(it) }
                    }
                    if (reply == null) StatsVisitsDataResult.Error(StatsErrorType.NETWORK_ERROR)
                    else { reply.gate?.await(); reply.result }
                }
                "fetchCountryViews" -> synchronized(countryQueue) {
                    countryCalls += mapOf("siteId" to args[0], "range" to args[1].toString())
                    countryQueue.pollFirst() ?: CountryViewsDataResult.Error(StatsErrorType.NETWORK_ERROR)
                }
                "fetchRegionViews" -> synchronized(regionQueue) {
                    regionCalls += mapOf("siteId" to args[0], "range" to args[1].toString())
                    regionQueue.pollFirst() ?: RegionViewsDataResult.Error(StatsErrorType.NETWORK_ERROR)
                }
                else -> throw UnsupportedOperationException("unused datasource method ${method.name}")
            }
        } as StatsDataSource
        repository = StatsRepository(
            dataSource,
            cache,
            AppLogWrapper(),
            Clock.fixed(Instant.parse(instant), ZoneOffset.UTC),
            Dispatchers.IO
        )
    }

    fun newViews(saved: Map<String, Any?> = emptyMap()) = ViewsStatsViewModel(
        selectedSiteRepository,
        accountStore,
        repository,
        resourceProvider,
        SavedStateHandle(saved),
        configuration,
        tracker
    ).also { vm ->
        views = vm
        renderJob?.cancel()
        renderJob = lifecycleScope.launch { vm.uiState.collect { render(it) } }
    }

    fun newLocations() = LocationsViewModel(
        selectedSiteRepository,
        accountStore,
        repository,
        resourceProvider,
        tracker
    ).also { vm ->
        locations = vm
        lifecycleScope.launch { vm.uiState.collect { summary.text = it.toString(); summary.maxLines = 4 } }
    }

    fun enqueueVisit(result: StatsVisitsDataResult, gate: CountDownLatch? = null, endDate: String? = null) {
        synchronized(visitsQueue) { visitsQueue.addLast(VisitReply(result, gate, endDate)) }
    }
}
