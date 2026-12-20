package org.wordpress.domaintiming.reference237

import androidx.lifecycle.ViewModelStore
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.launch
import kotlinx.coroutines.flow.collect
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.TestCoroutineScheduler
import kotlinx.coroutines.test.runTest
import kotlinx.coroutines.test.setMain
import kotlinx.coroutines.test.resetMain
import org.json.JSONArray
import org.json.JSONObject
import org.wordpress.android.ui.domains.DomainRegistrationCompletedEvent
import org.wordpress.android.ui.domains.management.newdomainsearch.NewDomainSearchViewModel
import org.wordpress.android.ui.domains.management.newdomainsearch.domainsfetcher.NewDomainsSearchRepository
import org.wordpress.android.ui.domains.management.purchasedomain.PurchaseDomainViewModel
import org.wordpress.android.ui.domains.usecases.CreateCartUseCase
import org.wordpress.android.util.analytics.AnalyticsTrackerWrapper

/** Executes original VM methods. No VM state, final UI state or expected outcome is injected. */
@OptIn(ExperimentalCoroutinesApi::class)
object PurchaseContractProbe {
    private fun label(state: PurchaseDomainViewModel.UiState): String = when (state) {
        PurchaseDomainViewModel.UiState.Initial -> "initial"
        PurchaseDomainViewModel.UiState.SubmittingJustDomainCart -> "submitting_domain_only_cart"
        PurchaseDomainViewModel.UiState.SubmittingSiteDomainCart -> "submitting_site_domain_cart"
        PurchaseDomainViewModel.UiState.ErrorSubmittingCart -> "error_submitting_cart"
        PurchaseDomainViewModel.UiState.ErrorInCheckout -> "error_checkout"
    }

    fun run(contract: JSONArray): JSONArray {
        val results = JSONArray()
        val selected = setOf("dm_state_006_purchase_mode_entry", "dm_state_007_cart_failure_retry",
            "dm_state_008_checkout_cancel", "dm_state_009_checkout_success")
        for (index in 0 until contract.length()) {
            val input = contract.getJSONObject(index)
            val id = input.getString("caseId")
            if (id !in selected) continue
            val scheduler = TestCoroutineScheduler()
            val dispatcher = StandardTestDispatcher(scheduler)
            val store = ViewModelStore()
            Dispatchers.setMain(dispatcher)
            try {
                runTest(dispatcher) {
                    val given = input.getJSONObject("given")
                    if (id == "dm_state_006_purchase_mode_entry") {
                        val proposal = given.getJSONObject("proposal")
                        val query = proposal.getString("domain").substringBefore('.')
                        val setup = JSONArray().put(JSONObject().put("query", query).put("atMs", 0)
                            .put("completion", JSONObject().put("atMs", 250)
                                .put("domains", JSONArray().put(proposal.getString("domain")))))
                        val dispatches = JSONArray()
                        val search = NewDomainSearchViewModel(dispatcher,
                            NewDomainsSearchRepository(scheduler, setup, dispatches), AnalyticsTrackerWrapper())
                        store.put("search", search)
                        val events = mutableListOf<NewDomainSearchViewModel.ActionEvent>()
                        val collector = launch { search.actionEvents.collect { events.add(it) } }
                        scheduler.runCurrent()
                        search.onSearchQueryChanged(query)
                        scheduler.runCurrent()
                        scheduler.advanceTimeBy(250)
                        scheduler.runCurrent()
                        val loaded = search.uiStateFlow.value as NewDomainSearchViewModel.UiState.PopulatedDomains
                        val actual = loaded.domains.single()
                        check(actual.domain == proposal.getString("domain") && actual.productId == proposal.getInt("productId"))
                        check(actual.price == proposal.getString("price") && actual.supportsPrivacy == proposal.getBoolean("supportsPrivacy"))
                        val before = dispatches.length()
                        search.onDomainTapped(actual)
                        scheduler.runCurrent()
                        val navigation = events.single() as NewDomainSearchViewModel.ActionEvent.PurchaseDomain
                        check(navigation.productId == actual.productId && navigation.domain == actual.domain && navigation.supportsPrivacy == actual.supportsPrivacy)
                        val cart = CreateCartUseCase(JSONArray())
                        val purchase = PurchaseDomainViewModel(dispatcher, cart, AnalyticsTrackerWrapper(),
                            navigation.productId, navigation.domain, navigation.supportsPrivacy)
                        store.put("purchase", purchase)
                        check(purchase.uiStateFlow.value == PurchaseDomainViewModel.UiState.Initial)
                        check(cart.calls.length() == 0 && dispatches.length() == before)
                        results.put(JSONObject().put("caseId", id).put("passed", true)
                            .put("entryEvent", JSONObject().put("productId", navigation.productId)
                                .put("domain", navigation.domain).put("supportsPrivacy", navigation.supportsPrivacy))
                            .put("initialUiState", label(purchase.uiStateFlow.value)).put("cartCalls", cart.calls)
                            .put("setupBoundary", "Populated source VM through configured repository response; visible purchase modes remain a separate original-app UI proof"))
                        collector.cancel()
                    } else {
                        val isRetry = id == "dm_state_007_cart_failure_retry"
                        val proposal = if (isRetry) given.getJSONObject("selectedProposal") else null
                        val domain = if (isRetry) proposal!!.getString("domain") else given.getJSONObject("checkout").getString("domain")
                        val cart = CreateCartUseCase(if (isRetry) given.getJSONArray("cartResponses") else JSONArray())
                        val analytics = AnalyticsTrackerWrapper()
                        val vm = PurchaseDomainViewModel(dispatcher, cart, analytics,
                            proposal?.getInt("productId") ?: 42, domain, proposal?.getBoolean("supportsPrivacy") ?: true)
                        store.put("purchase", vm)
                        val states = JSONArray()
                        val actions = mutableListOf<PurchaseDomainViewModel.ActionEvent>()
                        val stateCollector = launch { vm.uiStateFlow.collect {
                            states.put(JSONObject().put("atMs", scheduler.currentTime).put("state", label(it))
                                .put("originalClass", it.javaClass.simpleName))
                        } }
                        val actionCollector = launch { vm.actionEvents.collect { actions.add(it) } }
                        scheduler.runCurrent()
                        if (isRetry) {
                            vm.onNewDomainSelected()
                            scheduler.runCurrent()
                            scheduler.advanceTimeBy(10)
                            scheduler.runCurrent()
                            check(vm.uiStateFlow.value == PurchaseDomainViewModel.UiState.ErrorSubmittingCart)
                            check(cart.calls.length() == 1 && actions.isEmpty())
                            val boundary = states.length()
                            vm.onErrorButtonTapped()
                            scheduler.runCurrent()
                            vm.onNewDomainSelected()
                            scheduler.runCurrent()
                            scheduler.advanceTimeBy(10)
                            scheduler.runCurrent()
                            scheduler.advanceTimeBy(PurchaseDomainViewModel.loadingStateAnimationResetDelay)
                            scheduler.runCurrent()
                            val after = JSONArray()
                            for (position in boundary until states.length()) after.put(states.getJSONObject(position).getString("state"))
                            check(after.toString() == input.getJSONObject("expected").getJSONObject("state").getJSONArray("statesAfterEvent").toString())
                            check(cart.calls.length() == 2)
                            for (position in 0 until cart.calls.length()) {
                                val call = cart.calls.getJSONObject(position)
                                check(!call.getBoolean("sitePresent") && !call.getBoolean("temporary"))
                                check(call.getInt("productId") == proposal!!.getInt("productId") && call.getString("domain") == domain)
                                check(call.getBoolean("supportsPrivacy") == proposal.getBoolean("supportsPrivacy"))
                            }
                            val checkout = actions.single() as PurchaseDomainViewModel.ActionEvent.GoToDomainPurchasing
                            check(checkout.domain == domain)
                            results.put(JSONObject().put("caseId", id).put("passed", true).put("states", states)
                                .put("statesAfterEvent", after).put("cartCalls", cart.calls)
                                .put("checkoutAction", checkout.javaClass.simpleName).put("checkoutDomain", checkout.domain))
                        } else {
                            val callback = input.getJSONObject("event").getJSONObject("result")
                            val event = DomainRegistrationCompletedEvent(callback.getString("domainName"),
                                callback.getString("email"), callback.getBoolean("canceled"))
                            check(event.domainName == domain)
                            val returned = vm.onDomainRegistrationComplete(event)
                            scheduler.runCurrent()
                            check(returned === event)
                            check(actions.single() == PurchaseDomainViewModel.ActionEvent.OpenDomainManagement)
                            check(vm.uiStateFlow.value == PurchaseDomainViewModel.UiState.Initial && cart.calls.length() == 0)
                            val actual = returned as DomainRegistrationCompletedEvent
                            results.put(JSONObject().put("caseId", id).put("passed", true)
                                .put("actualSourceEvent", JSONObject().put("domainName", actual.domainName)
                                    .put("email", actual.email).put("canceled", actual.canceled))
                                .put("state", label(vm.uiStateFlow.value)).put("action", actions.single().javaClass.simpleName)
                                .put("cartCalls", cart.calls).put("analyticsRawStatNames", JSONArray(analytics.observed))
                                .put("bridgeBoundary", "Exact callback DTO fed to original VM; real ActivityResult parser and native UI are separately exercised by original-app checkout reports"))
                        }
                        stateCollector.cancel()
                        actionCollector.cancel()
                    }
                    store.clear()
                    scheduler.runCurrent()
                }
            } finally {
                store.clear()
                Dispatchers.resetMain()
            }
        }
        check(results.length() == 4)
        return results
    }
}
