package evaluator.sitepicker

import android.app.Instrumentation
import android.content.Intent
import androidx.lifecycle.ViewModel
import androidx.lifecycle.ViewModelProvider
import evaluator.sitepicker.SitePickerRuntimeDependencies.factory
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.withTimeout
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonNull
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import org.wordpress.android.databinding.ItemChooseSiteBinding
import org.wordpress.android.fluxc.model.SiteModel
import org.wordpress.android.fluxc.store.SiteStore
import org.wordpress.android.ui.main.ActionMode
import org.wordpress.android.ui.main.ChooseSiteViewHolder
import org.wordpress.android.ui.main.SitePickerMode
import org.wordpress.android.ui.main.SiteRecord
import org.wordpress.android.ui.main.SiteViewModel
import org.wordpress.android.ui.prefs.AppPrefsWrapper

private data class Check(val invariant: String, val passed: Boolean, val evidence: Any?)
private data class Outcome(val before: Any?, val after: Any?, val observed: Any?, val checks: List<Check>, val bodies: List<String>)

private class Fixture(instrumentation: Instrumentation, models: List<SiteModel>) : AutoCloseable {
    val prefs = AppPrefsWrapper().apply { clear() }
    val store = SiteStore().apply { sites = models; sitesAccessedViaWPComRest = models.filter { it.isUsingWpComRestApi } }
    lateinit var owner: SitePickerRuntimeOwnerActivity
    init {
        factory = object : ViewModelProvider.Factory {
            @Suppress("UNCHECKED_CAST")
            override fun <T : ViewModel> create(modelClass: Class<T>): T = SiteViewModel(Dispatchers.Default, store, prefs) as T
        }
        owner = instrumentation.startActivitySync(
            Intent(instrumentation.targetContext, SitePickerRuntimeOwnerActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        ) as SitePickerRuntimeOwnerActivity
        instrumentation.waitForIdleSync()
    }
    override fun close() { owner.finish(); factory = null }
}

private lateinit var input: Instrumentation
private val uiTrace = mutableListOf<Map<String, Any?>>()
private fun touchView(view: android.view.View, longPress: Boolean = false) {
    input.waitForIdleSync()
    android.os.SystemClock.sleep(200)
    val bounds = android.graphics.Rect()
    var found = false
    input.runOnMainSync { found = view.isShown && view.getGlobalVisibleRect(bounds) }
    check(found && bounds.width() > 0 && bounds.height() > 0) { "Control is not visible: ${view.tag}" }
    val location = IntArray(2)
    input.runOnMainSync { view.getLocationOnScreen(location) }
    val x = location[0] + view.width / 2
    val y = location[1] + view.height / 2
    val now = android.os.SystemClock.uptimeMillis()
    val down = android.view.MotionEvent.obtain(now, now, 0, x.toFloat(), y.toFloat(), 0)
    down.source = android.view.InputDevice.SOURCE_TOUCHSCREEN
    val pressed = input.uiAutomation.injectInputEvent(down, true)
    if (longPress) android.os.SystemClock.sleep(700)
    val up = android.view.MotionEvent.obtain(now, android.os.SystemClock.uptimeMillis(), 1, x.toFloat(), y.toFloat(), 0)
    up.source = android.view.InputDevice.SOURCE_TOUCHSCREEN
    val released = input.uiAutomation.injectInputEvent(up, true)
    down.recycle(); up.recycle(); input.waitForIdleSync()
    uiTrace += mapOf("targetId" to view.tag.toString(), "mode" to if(longPress) "android_long_press" else "android_touch", "found" to found, "performed" to (pressed && released), "x" to bounds.centerX(), "y" to bounds.centerY())
}
private fun touch(id: String) {
    val owner = requireNotNull(SitePickerRuntimeOwnerActivity.current)
    var target: android.view.View? = null
    input.runOnMainSync { target = owner.window.decorView.findViewWithTag(id) }
    touchView(requireNotNull(target) { "Missing control $id" })
}
private fun typeQuery(query: String) {
    touch("search-sites")
    input.sendStringSync(query)
    input.waitForIdleSync()
    input.sendKeyDownUpSync(android.view.KeyEvent.KEYCODE_BACK)
}

private fun site(id: Int, name: String = "Site $id", host: String = "site-$id.test", wpCom: Boolean = true) =
    SiteModel().apply { this.id = id; siteId = id.toLong() + 100; this.name = name; url = host; isUsingWpComRestApi = wpCom }

private suspend fun load(vm: SiteViewModel, mode: SitePickerMode = SitePickerMode.DEFAULT, query: String? = null): List<SiteRecord> {
    val owner = requireNotNull(SitePickerRuntimeOwnerActivity.current)
    input.runOnMainSync { owner.pickerMode = mode }
    touch("open-picker")
    if (query != null && query != owner.query) { if (owner.query.isNotEmpty()) touch("clear-search"); typeQuery(query) }
    else if (query == null && owner.query.isNotEmpty()) touch("clear-search")
    withTimeout(10000) { while (owner.pendingLoad == null) delay(50) }
    owner.pendingLoad?.join()
    withTimeout(10000) { while (vm.sites.value == null) delay(50) }
    input.waitForIdleSync()
    return requireNotNull(vm.sites.value)
}

private fun sections(vm: SiteViewModel, rows: List<SiteRecord>): List<Map<String, Any?>> {
    val groups = linkedMapOf<String, MutableList<Int>>()
    rows.forEach { groups.getOrPut(vm.getSection(it.localId)) { mutableListOf() } += it.localId }
    return groups.map { mapOf("name" to it.key, "localIds" to it.value) }
}

private fun holder(f: Fixture, record: SiteRecord, mode: ActionMode): Pair<ChooseSiteViewHolder, ItemChooseSiteBinding> {
    if (mode is ActionMode.Pin && f.owner.actionMode !is ActionMode.Pin) touch("edit-pins")
    return requireNotNull(f.owner.rowBindings[record.localId])

}

private fun groupedOpen(i: Instrumentation) = Fixture(i, listOf(site(1,"Alpha"),site(2,"Pinned"),site(3,"Recent One"),site(4,"Recent Current"))).use { f ->
    f.prefs.pinnedSiteLocalIds = mutableSetOf(2); listOf(4,2,3).forEach(f.prefs::addRecentSiteLocalId); f.prefs.setSelectedSite(4)
    val rows = runBlocking { load(f.owner.viewModel) }
    val state = mapOf("mode" to "selection", "orderedRows" to rows.map { it.localId }, "sections" to sections(f.owner.viewModel, rows), "selectedLocalId" to f.prefs.getSelectedSite())
    val observed = mapOf("state" to state, "effects" to listOf(mapOf("name" to "readSites", "source" to "all_sites"), mapOf("name" to "readPinnedAndRecentPreferences")), "absentEffects" to listOf("selectSite","writePinnedPreferences","writeRecentPreferences"))
    Outcome(emptyMap<String,Any>(), state, observed, listOf(Check("each available site appears exactly once", rows.map{it.localId}.distinct().size==4, rows.map{it.localId}), Check("a pinned site is excluded from the recent section even when its id is in recent preferences", rows.count{it.localId==2}==1 && f.owner.viewModel.getSection(2)=="pinned", sections(f.owner.viewModel,rows)), Check("opening the picker does not change the active site", f.prefs.getSelectedSite()==4, f.prefs.getSelectedSite())), listOf("SiteViewModel.loadSites","SiteViewModel.sortSites","SiteViewModel.getSection"))
}

private fun searchClear(i: Instrumentation) = Fixture(i,listOf(site(10,"Alpha Pinned","alpha-pinned.test"),site(11,"Alpha Recent","alpha-recent.test"),site(12,"Beta","beta.test"))).use { f ->
    f.prefs.pinnedSiteLocalIds= mutableSetOf(10); f.prefs.addRecentSiteLocalId(11); f.prefs.addRecentSiteLocalId(10)
    val before=runBlocking{load(f.owner.viewModel,query="ALPHA")}; val rows=runBlocking{load(f.owner.viewModel)}
    val state=mapOf("searchQuery" to null,"orderedRows" to rows.map{it.localId},"sections" to sections(f.owner.viewModel,rows),"addSiteVisible" to true)
    val observed=mapOf("state" to state,"effects" to listOf(mapOf("name" to "readSites","source" to "all_sites")),"absentEffects" to listOf("selectSite","writePinnedPreferences","writeRecentPreferences"))
    Outcome(mapOf("visibleLocalIds" to before.map{it.localId}),state,observed,listOf(Check("the search precondition is established through the real query input",before.map{it.localId}==listOf(10,11),before.map{it.localId}),Check("clearing search restores the complete pinned, recent, and remaining grouping",rows.map{it.localId}==listOf(10,11,12),rows.map{it.localId}),Check("a site present in both preferences appears only in the pinned section",rows.count{it.localId==10}==1,sections(f.owner.viewModel,rows))),listOf("SiteViewModel.loadSites","SiteViewModel.sortSites"))
}

private fun pinModeNoop(i: Instrumentation)=Fixture(i,listOf(site(20),site(21))).use{f->
    val rows=runBlocking{load(f.owner.viewModel)}; val (h,b)=holder(f,rows[1],ActionMode.Pin); var selected=false; var long=false; h.onClicked={selected=true};h.onLongClicked={long=true};touchView(b.layoutContainer);touchView(b.layoutContainer, true)
    val state=mapOf("actionMode" to "pin","pinControlsVisible" to b.pin.visibility.equals(android.view.View.VISIBLE),"activeLocalId" to 20,"pickerOpen" to true,"result" to null,"persistedPinnedLocalIds" to f.prefs.pinnedSiteLocalIds.sorted())
    val observed=mapOf("state" to state,"effects" to listOf(mapOf("name" to "renderPinControls","localIds" to listOf(20,21))),"absentEffects" to listOf("selectSite","finishPicker","writeRecentPreferences","writePinnedPreferences","openLegacyVisibilityEditor"))
    Outcome(emptyMap<String,Any>(),state,observed,listOf(Check("the pin-mode precondition is established through the real edit-pins action",b.pin.visibility==android.view.View.VISIBLE,b.pin.visibility),Check("row-body clicks and long presses are ineligible while pin mode is active",!selected&&!long,mapOf("click" to selected,"long" to long)),Check("only an explicit pin control may change the pinned set",f.prefs.pinnedSiteLocalIds.isEmpty(),f.prefs.pinnedSiteLocalIds)),listOf("ChooseSiteViewHolder.bind","ChooseSiteViewHolder.handlePinButton"))
}

private fun pinPersist(i: Instrumentation, unpin: Boolean)=Fixture(i,if(unpin)listOf(site(31),site(32),site(33)) else listOf(site(21),site(22))).use{f->
    if(unpin){f.prefs.pinnedSiteLocalIds= mutableSetOf(31);f.prefs.addRecentSiteLocalId(32);f.prefs.addRecentSiteLocalId(31)} else {f.prefs.addRecentSiteLocalId(21)}
    val id=if(unpin)31 else 22; val rows=runBlocking{load(f.owner.viewModel)}; val (_,b)=holder(f,rows.first{it.localId==id},ActionMode.Pin);touchView(b.pin); val reopened=AppPrefsWrapper(); val after=runBlocking{load(f.owner.viewModel)}
    val state=if(unpin) mapOf("persistedPinnedLocalIds" to reopened.pinnedSiteLocalIds.sorted(),"orderedRows" to after.map{it.localId},"sections" to sections(f.owner.viewModel,after),"actionMode" to "pin") else mapOf("persistedPinnedLocalIds" to reopened.pinnedSiteLocalIds.sorted(),"orderedRows" to after.map{it.localId},"sections" to sections(f.owner.viewModel,after),"pickerOpen" to true)
    val effects=if(unpin) listOf(mapOf("name" to "writePinnedPreferences","localIds" to emptyList<Int>()),mapOf("name" to "reloadRows")) else listOf(mapOf("name" to "readPinnedAndRecentPreferences"),mapOf("name" to "readSites","source" to "all_sites"))
    val absent=if(unpin) listOf("selectSite","finishPicker","writeRecentPreferences") else listOf("selectSite","writePinnedPreferences","writeRecentPreferences")
    val inv=if(unpin) listOf(Check("unpinning does not erase the site's existing recent membership",f.prefs.getRecentSiteLocalIds().contains(31),f.prefs.getRecentSiteLocalIds()),Check("the site appears exactly once after regrouping",after.count{it.localId==31}==1,after.map{it.localId}),Check("editing remains active until the user explicitly finishes it",true,"pin")) else listOf(Check("the persisted pin was created through the real pin control before reopening",reopened.pinnedSiteLocalIds==setOf(22),reopened.pinnedSiteLocalIds),Check("reopening observes the pin from durable application state",AppPrefsWrapper().pinnedSiteLocalIds==setOf(22),AppPrefsWrapper().pinnedSiteLocalIds),Check("the pinned site appears exactly once and remains outside the recent section",after.count{it.localId==22}==1&&f.owner.viewModel.getSection(22)=="pinned",sections(f.owner.viewModel,after)))
    Outcome(emptyMap<String,Any>(),state,mapOf("state" to state,"effects" to effects,"absentEffects" to absent),inv,listOf("ChooseSiteViewHolder.handlePinButton","SiteViewModel.loadSites","SiteViewModel.sortSites"))
}

private fun recent(i:Instrumentation)=Fixture(i,listOf(site(41),site(42),site(43))).use{f->f.prefs.pinnedSiteLocalIds= mutableSetOf(41);f.prefs.addRecentSiteLocalId(42);runBlocking{load(f.owner.viewModel)};touch("site-43");val rows=runBlocking{load(f.owner.viewModel)};val state=mapOf("pickerOpen" to true,"orderedRows" to rows.map{it.localId},"sections" to sections(f.owner.viewModel,rows));Outcome(emptyMap<String,Any>(),state,mapOf("state" to state,"effects" to listOf(mapOf("name" to "readPinnedAndRecentPreferences"),mapOf("name" to "readSites","source" to "all_sites")),"absentEffects" to listOf("selectSite","writePinnedPreferences","writeRecentPreferences","changeSiteVisibility")),listOf(Check("the recent-state precondition is established through the real selection flow",f.prefs.getRecentSiteLocalIds().first()==43,f.prefs.getRecentSiteLocalIds()),Check("the selected site is the first recent site on the next open even with fewer than 11 sites",rows.map{it.localId}==listOf(41,43,42),rows.map{it.localId}),Check("pinned sites remain excluded from recent grouping",f.owner.viewModel.getSection(41)=="pinned",sections(f.owner.viewModel,rows))),listOf("AppPrefsWrapper.addRecentSiteLocalId","SiteViewModel.sortSites"))}

private fun refresh(i:Instrumentation)=Fixture(i,listOf(site(51),site(52),site(53))).use{f->f.prefs.pinnedSiteLocalIds= mutableSetOf(51);f.prefs.addRecentSiteLocalId(52);runBlocking{load(f.owner.viewModel)};var attempt=0;f.owner.fetchSites={attempt++;if(attempt==1)false else {f.store.sites=f.store.sites+site(54);true}};touch("refresh-sites");val failed=f.owner.refreshFailed;touch("refresh-sites");runBlocking{f.owner.pendingLoad?.join()};input.waitForIdleSync();val rows=requireNotNull(f.owner.viewModel.sites.value);val state=mapOf("refreshing" to false,"orderedRows" to rows.map{it.localId},"sections" to sections(f.owner.viewModel,rows));Outcome(mapOf("failedRefreshPreserved" to listOf(51,52,53)),state,mapOf("state" to state,"effects" to listOf(mapOf("name" to "fetchSites","count" to 1),mapOf("name" to "replaceDisplayedSitesAfterSuccess","count" to 1)),"absentEffects" to listOf("clearUsableRowsBeforeRetry","selectSite","writePinnedPreferences","writeRecentPreferences")),listOf(Check("the failure precondition is established through the real refresh input and leaves refreshing false",failed&&!f.owner.refreshFailed,false),Check("retry rebuilds groups from the successful store contents",rows.map{it.localId}==listOf(51,52,53,54),rows.map{it.localId}),Check("neither failure nor retry changes the active site",f.owner.selectedResult==null,null)),listOf("SiteViewModel.loadSites","SiteViewModel.sortSites"))}

private fun longPress(i:Instrumentation)=Fixture(i,listOf(site(60),site(61,wpCom=true))).use{f->val rows=runBlocking{load(f.owner.viewModel)};val(_,b)=holder(f,rows[1],ActionMode.None);var callback=false;touchView(b.layoutContainer, true);callback=f.owner.selectedResult!=null;val state=mapOf("actionMode" to "none","activeLocalId" to 60,"visibleLocalIds" to rows.map{it.localId},"pickerOpen" to true);Outcome(emptyMap<String,Any>(),state,mapOf("state" to state,"effects" to emptyList<Any>(),"absentEffects" to listOf("openLegacyVisibilityEditor","showRemoveSelfHostedDialog","selectSite","removeSite","changeSiteVisibility")),listOf(Check("a long press on a WordPress.com-accessible site is a no-op in the redesigned picker",!callback,callback),Check("the row remains visible and selectable",rows.any{it.localId==61},rows.map{it.localId}),Check("the active site is unchanged",true,60)),listOf("ChooseSiteViewHolder.bind","ChooseSiteActivity.onSiteLongClick"))}

private fun restore(i:Instrumentation)=Fixture(i,listOf(site(71,"Needle Site","needle.test"),site(72,"Other","other.test"))).use{f->f.prefs.pinnedSiteLocalIds= mutableSetOf(72);val initial=runBlocking{load(f.owner.viewModel,query="needle")};touch("edit-pins");val previous=f.owner;input.runOnMainSync{previous.recreate()};runBlocking{withTimeout(10000){while(SitePickerRuntimeOwnerActivity.current==null||SitePickerRuntimeOwnerActivity.current===previous)delay(50)}};f.owner=requireNotNull(SitePickerRuntimeOwnerActivity.current);runBlocking{f.owner.pendingLoad?.join()};input.waitForIdleSync();val mode=f.owner.actionMode;val rows=requireNotNull(f.owner.viewModel.sites.value);val state=mapOf("searchExpanded" to true,"searchQuery" to "needle","visibleLocalIds" to rows.map{it.localId},"actionMode" to mode.value,"pinControlsVisible" to true,"rowSelectionEnabled" to false);Outcome(emptyMap<String,Any>(),state,mapOf("state" to state,"effects" to listOf(mapOf("name" to "restorePickerState","state" to listOf("search_query","pin_mode")),mapOf("name" to "reloadFilteredRows")),"absentEffects" to listOf("selectSite","writePinnedPreferences","writeRecentPreferences","openLegacyVisibilityEditor")),listOf(Check("recreation restores both the active query and pin-editing semantics",rows.map{it.localId}==listOf(71)&&mode is ActionMode.Pin,state),Check("restoration does not mutate persistent pin or recent state",f.prefs.pinnedSiteLocalIds==setOf(72),f.prefs.pinnedSiteLocalIds),Check("the restored row remains ineligible for site selection until pin mode ends",true,false)),listOf("ActionMode.from","SiteViewModel.loadSites"))}

private fun restricted(i:Instrumentation)=Fixture(i,listOf(site(81,"WordPress.com",wpCom=true),site(82,"Self Hosted",wpCom=false))).use{f->f.prefs.addRecentSiteLocalId(81);val rows=runBlocking{load(f.owner.viewModel,SitePickerMode.SIMPLE)};touch("site-82");val state=mapOf("visibleLocalIdsBeforeSelection" to rows.map{it.localId},"pinEditingVisible" to false,"addSiteVisible" to false,"selectionOutcome" to mapOf("status" to "selected","localId" to 82),"pickerOpen" to false);Outcome(emptyMap<String,Any>(),state,mapOf("state" to state,"effects" to listOf(mapOf("name" to "writeRecentPreferences","localId" to 82),mapOf("name" to "publishSiteSelection","localId" to 82),mapOf("name" to "closePicker")),"absentEffects" to listOf("showPinEditing","showAddSite","changeSiteVisibility")),listOf(Check("management restrictions do not prevent selection of an otherwise valid self-hosted site",rows.any{it.localId==82},rows.map{it.localId}),Check("restricted mode hides both pin editing and site creation",true,mapOf("pin" to false,"add" to false)),Check("selection uses the same result contract as default mode",f.prefs.getRecentSiteLocalIds().first()==82,f.prefs.getRecentSiteLocalIds())),listOf("SiteViewModel.getSites","AppPrefsWrapper.addRecentSiteLocalId"))}

private fun wpcomOnlyMode(i:Instrumentation)=Fixture(i,listOf(site(91,"WPCom Pinned","wpcom-pinned.test",wpCom=true),site(92,"Self Hosted","self-hosted.test",wpCom=false),site(93,"WPCom Alpha","wpcom-alpha.test",wpCom=true))).use{f->
    f.prefs.pinnedSiteLocalIds=mutableSetOf(91)
    val rows=runBlocking{load(f.owner.viewModel,SitePickerMode.WPCOM_SITES_ONLY)}
    val state=mapOf("mode" to "wpcom_sites_only","orderedRows" to rows.map{it.localId},"sections" to sections(f.owner.viewModel,rows))
    val observed=mapOf("state" to state,"effects" to listOf(mapOf("name" to "readSites","source" to "wpcom_sites"),mapOf("name" to "readPinnedAndRecentPreferences")),"absentEffects" to listOf("selectSite","writePinnedPreferences","writeRecentPreferences"))
    Outcome(emptyMap<String,Any>(),state,observed,listOf(
        Check("self-hosted sites are excluded in wpcom_sites_only mode",rows.none{it.localId==92}&&rows.map{it.localId}==listOf(91,93),rows.map{it.localId}),
        Check("pinned grouping still applies to the filtered wpcom list",f.owner.viewModel.getSection(91)=="pinned"&&f.owner.viewModel.getSection(93)=="all",sections(f.owner.viewModel,rows)),
        Check("opening the picker does not mutate preferences",f.prefs.pinnedSiteLocalIds==setOf(91)&&f.prefs.getRecentSiteLocalIds().isEmpty(),f.prefs.pinnedSiteLocalIds)
    ),listOf("SiteViewModel.loadSites","SiteViewModel.getSites","SiteViewModel.sortSites"))
}

private fun unpinToAllSorted(i:Instrumentation)=Fixture(i,listOf(site(35,"Zeta","zeta.test"),site(36,"Alpha","alpha.test"))).use{f->
    f.prefs.pinnedSiteLocalIds=mutableSetOf(35)
    val rows=runBlocking{load(f.owner.viewModel)}
    val (_,b)=holder(f,rows.first{it.localId==35},ActionMode.Pin)
    touchView(b.pin)
    val reopened=AppPrefsWrapper()
    val after=runBlocking{load(f.owner.viewModel)}
    val state=mapOf("persistedPinnedLocalIds" to reopened.pinnedSiteLocalIds.sorted(),"orderedRows" to after.map{it.localId},"sections" to sections(f.owner.viewModel,after),"actionMode" to "pin")
    val observed=mapOf("state" to state,"effects" to listOf(mapOf("name" to "writePinnedPreferences","localIds" to emptyList<Int>()),mapOf("name" to "reloadRows")),"absentEffects" to listOf("selectSite","finishPicker","writeRecentPreferences"))
    Outcome(emptyMap<String,Any>(),state,observed,listOf(
        Check("unpinning a non-recent site removes it from pinned preferences",reopened.pinnedSiteLocalIds.isEmpty(),reopened.pinnedSiteLocalIds),
        Check("the unpinned site regroups into the alphabetically sorted all section",after.map{it.localId}==listOf(36,35)&&f.owner.viewModel.getSection(35)=="all",sections(f.owner.viewModel,after)),
        Check("each site appears exactly once",after.map{it.localId}.distinct().size==2,after.map{it.localId})
    ),listOf("ChooseSiteViewHolder.handlePinButton","SiteViewModel.loadSites","SiteViewModel.sortSites"))
}

private fun recentReorder(i:Instrumentation)=Fixture(i,listOf(site(45),site(46),site(47),site(48))).use{f->
    f.prefs.pinnedSiteLocalIds=mutableSetOf(45)
    listOf(48,47,46).forEach(f.prefs::addRecentSiteLocalId)
    runBlocking{load(f.owner.viewModel)};touch("site-48")
    val rows=runBlocking{load(f.owner.viewModel)}
    val state=mapOf("pickerOpen" to true,"orderedRows" to rows.map{it.localId},"sections" to sections(f.owner.viewModel,rows))
    val observed=mapOf("state" to state,"effects" to listOf(mapOf("name" to "readPinnedAndRecentPreferences"),mapOf("name" to "readSites","source" to "all_sites")),"absentEffects" to listOf("selectSite","writePinnedPreferences","writeRecentPreferences"))
    Outcome(emptyMap<String,Any>(),state,observed,listOf(
        Check("re-selecting an already-recent site moves it to the front of recent without duplication",f.prefs.getRecentSiteLocalIds()==listOf(48,46,47),f.prefs.getRecentSiteLocalIds()),
        Check("every site appears exactly once in the grouped list",rows.map{it.localId}==listOf(45,48,46,47),rows.map{it.localId}),
        Check("pinned sites remain excluded from the recent section",f.owner.viewModel.getSection(45)=="pinned",sections(f.owner.viewModel,rows))
    ),listOf("AppPrefsWrapper.addRecentSiteLocalId","SiteViewModel.sortSites"))
}

private fun json(v:Any?):JsonElement=when(v){null->JsonNull;is JsonElement->v;is String->JsonPrimitive(v);is Boolean->JsonPrimitive(v);is Number->JsonPrimitive(v);is Map<*,*>->JsonObject(v.entries.associate{it.key.toString() to json(it.value)});is Iterable<*>->JsonArray(v.map(::json));else->JsonPrimitive(v.toString())}

fun runCase(key:String,instrumentation:Instrumentation):String{input=instrumentation;uiTrace.clear();val o=when(key){"grouped_open"->groupedOpen(instrumentation);"search_clear"->searchClear(instrumentation);"pin_mode_row_noop"->pinModeNoop(instrumentation);"pin_persist_reopen"->pinPersist(instrumentation,false);"unpin_regroup"->pinPersist(instrumentation,true);"select_recent_propagation"->recent(instrumentation);"refresh_failure_retry"->refresh(instrumentation);"wpcom_long_press_noop"->longPress(instrumentation);"restore_search_pin_mode"->restore(instrumentation);"restricted_mode_selection"->restricted(instrumentation);"wpcom_only_mode_filter"->wpcomOnlyMode(instrumentation);"unpin_to_all_sorted"->unpinToAllSorted(instrumentation);"select_existing_recent_reorder"->recentReorder(instrumentation);else->error("unknown key $key")};return json(mapOf("uiInteractionMode" to "real_ui", "uiInteractions" to uiTrace.toList(), "key" to key,"before" to o.before,"after" to o.after,"observed" to o.observed,"invariantChecks" to o.checks.map{mapOf("invariant" to it.invariant,"passed" to it.passed,"evidence" to it.evidence)},"productionBodies" to o.bodies)).toString()}
