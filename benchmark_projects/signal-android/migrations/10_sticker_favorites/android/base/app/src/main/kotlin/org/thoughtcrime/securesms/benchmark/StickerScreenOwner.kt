/*
 * Page owner of Signal's sticker screens (v8.30.3 base): wires the v8.30.3 keyboard, preview and management screens
 * while keeping the exact public integration contract.
 */
package org.thoughtcrime.securesms.benchmark

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject
import org.signal.mediakeyboard.data.KeyboardSticker
import org.signal.mediakeyboard.screens.sticker.StickerPageScreenEvents
import org.thoughtcrime.securesms.benchmark.sdk.EffectLog
import org.thoughtcrime.securesms.benchmark.sdk.FixtureAccountValues
import org.thoughtcrime.securesms.benchmark.sdk.FixtureBlobStore
import org.thoughtcrime.securesms.benchmark.sdk.FixtureClock
import org.thoughtcrime.securesms.benchmark.sdk.FixtureExecutor
import org.thoughtcrime.securesms.benchmark.sdk.FixtureJobManager
import org.thoughtcrime.securesms.benchmark.sdk.FixtureMessageSender
import org.thoughtcrime.securesms.benchmark.sdk.FixturePlatformUi
import org.thoughtcrime.securesms.benchmark.sdk.FixtureRemoteConfig
import org.thoughtcrime.securesms.benchmark.sdk.FixtureSqlDatabase
import org.thoughtcrime.securesms.benchmark.sdk.FixtureStorageService
import org.thoughtcrime.securesms.conversation.v2.ConversationFragment
import org.thoughtcrime.securesms.database.StickerLocator
import org.thoughtcrime.securesms.database.model.StickerPackId
import org.thoughtcrime.securesms.dependencies.AppDependencies
import org.thoughtcrime.securesms.dependencies.AppDependencyProvider
import org.thoughtcrime.securesms.stickers.manage.StickerManagementActivity

class StickerScreenOwner(@Suppress("unused") private val context: Context) {
    private val log = EffectLog()
    private val trace = mutableListOf<String>()
    private lateinit var clock: FixtureClock
    private lateinit var executor: FixtureExecutor
    private lateinit var database: FixtureSqlDatabase
    private lateinit var blobs: FixtureBlobStore
    private lateinit var conversation: ConversationFragment
    private var management: StickerManagementActivity? = null

    fun mount(given: JSONObject) {
        trace += "StickerScreenOwner.mount"
        clock = FixtureClock()
        executor = FixtureExecutor()
        database = FixtureSqlDatabase(given)
        blobs = FixtureBlobStore(given, log)
        AppDependencies.init(
            AppDependencyProvider(
                mainScheduler = clock,
                backgroundExecutor = executor,
                clock = clock,
                database = database,
                blobStore = blobs,
                remoteConfig = FixtureRemoteConfig(given),
                accountValues = FixtureAccountValues(given),
                jobManager = FixtureJobManager(log),
                storageService = FixtureStorageService(log),
                messageSender = FixtureMessageSender(log),
                platformUi = FixturePlatformUi(log)
            )
        )
        conversation = ConversationFragment()
        management = null
        log.clear()
    }

    private fun drainAll() {
        while (true) {
            clock.drainDue()
            if (!executor.drain()) break
        }
        clock.drainDue()
    }

    private fun kb() = conversation.keyboard ?: error("sticker keyboard is not open")
    private fun sheet() = conversation.previewSheet ?: error("sticker preview sheet is not open")
    private fun mgmt() = management ?: error("sticker management is not open")

    private fun findKeyboardSticker(packId: String?, targetPackId: String, stickerId: Long): KeyboardSticker {
        val state = kb().state
        val pack = if (packId != null) {
            state.packs.firstOrNull { it.id == packId }
        } else {
            state.packs.firstOrNull { p -> p.stickers.any { it.packId == targetPackId && it.stickerId == stickerId } }
        } ?: error("keyboard pack not found")
        return pack.stickers.firstOrNull { it.packId == targetPackId && it.stickerId == stickerId }
            ?: error("sticker $targetPackId/$stickerId not found in pack ${pack.id}")
    }

    fun dispatch(event: JSONObject) {
        val name = event.getString("name")
        trace += "StickerScreenOwner.$name"
        when (name) {
            "stickerSequence" -> {
                val steps = event.getJSONArray("steps")
                for (i in 0 until steps.length()) {
                    dispatch(steps.getJSONObject(i))
                }
            }
            "openKeyboard" -> conversation.openStickerKeyboard()
            "closeKeyboard" -> conversation.closeStickerKeyboard()
            "keyboardTapPack" -> kb().onEvent(StickerPageScreenEvents.PackSelected(event.getString("packId")))
            "keyboardSearch" -> kb().onEvent(StickerPageScreenEvents.SearchQueryChanged(event.getString("query")))
            "keyboardTapSticker" -> {
                val s = findKeyboardSticker(event.optString("sectionId").ifEmpty { null }, event.getString("packId"), event.getLong("stickerId"))
                kb().onEvent(StickerPageScreenEvents.StickerSendClicked(s))
            }
            "keyboardLongPressSticker" -> {
                val s = findKeyboardSticker(event.optString("sectionId").ifEmpty { null }, event.getString("packId"), event.getLong("stickerId"))
                kb().onEvent(StickerPageScreenEvents.StickerLongPressed(s))
            }
            "keyboardAddToFavorites",
            "keyboardRemoveFavorite",
            "keyboardConfirmRemoveFavorite",
            "keyboardCancelRemoveFavorite",
            "keyboardMoveFavoriteToTop" -> Unit
            "keyboardRemovePack" -> kb().onEvent(StickerPageScreenEvents.RemoveStickerPackClicked(event.getString("packId"), event.getString("packKey")))
            "keyboardConfirmRemovePack" -> kb().onEvent(StickerPageScreenEvents.RemoveStickerPackConfirmed)
            "keyboardCancelRemovePack" -> kb().onEvent(StickerPageScreenEvents.RemoveStickerPackCanceled)
            "keyboardClearRecents" -> kb().onEvent(StickerPageScreenEvents.ClearRecentStickersClicked)
            "openStickerPreview" -> conversation.openStickerPreview(
                StickerLocator(
                    event.getString("packId"),
                    event.getString("packKey"),
                    event.getInt("stickerId"),
                    event.optString("emoji", "")
                )
            )
            "previewFavoriteClick" -> sheet().onFavoriteClick()
            "previewRemoveFavoriteConfirm" -> sheet().onRemoveFavoriteConfirm()
            "previewRemoveFavoriteDeny" -> sheet().onRemoveFavoriteDeny()
            "previewDismiss" -> sheet().dismissAllowingStateLoss()
            "openManagement" -> management = StickerManagementActivity().also { it.onCreate() }
            "managementResume" -> mgmt().onResume()
            "managementMenuClick" -> mgmt().onMenuItemClick(StickerPackId(event.getString("packId")), event.getString("item"))
            "managementDialogConfirm" -> mgmt().onDialogConfirm()
            "managementDialogDeny" -> mgmt().onDialogDeny()
            "managementSnackbarAction" -> mgmt().onSnackbarAction()
            "managementSnackbarDismiss" -> mgmt().onSnackbarDismissed()
            "managementToggleSelect" -> {
                val id = StickerPackId(event.getString("packId"))
                val s = mgmt().viewModel.uiState
                val pack = (s.blessedPacks + s.notBlessedPacks + s.installedPacks).firstOrNull { it.id == id }
                    ?: error("pack ${id.value} not found")
                mgmt().viewModel.toggleSelection(pack)
            }
            "managementRemoveSelected" -> mgmt().viewModel.onUninstallStickerPacksRequested(mgmt().viewModel.uiState.selectedPackIds)
            "closeManagement" -> {
                mgmt().onDestroy()
                management = null
            }
            "advanceClock" -> clock.advance(event.getLong("ms"))
            else -> throw IllegalArgumentException("Unsupported sticker event: $name")
        }
        drainAll()
    }

    fun snapshot(): JSONObject {
        val kbJson: Any = conversation.keyboard?.state?.let { st ->
            JSONObject()
                .put("favoritesEnabled", false)
                .put("selectedPackId", st.selectedPackId ?: JSONObject.NULL)
                .put("searchQuery", st.searchQuery)
                .put("hasNoSearchResults", st.hasNoSearchResults)
                .put("confirmRemovePack", st.confirmRemovePack?.packId ?: JSONObject.NULL)
                .put("confirmRemoveFavorite", JSONObject.NULL)
                .put("packs", JSONArray().apply {
                    st.packs.forEach { p ->
                        put(JSONObject()
                            .put("id", p.id)
                            .put("packKey", p.packKey ?: JSONObject.NULL)
                            .put("title", p.title ?: JSONObject.NULL)
                            .put("isEmptyFavorites", false)
                            .put("stickerCount", p.stickers.size)
                            .put("stickers", JSONArray().apply {
                                p.stickers.take(10).forEach { s ->
                                    put(JSONObject()
                                        .put("packId", s.packId)
                                        .put("stickerId", s.stickerId)
                                        .put("emoji", s.emoji ?: JSONObject.NULL)
                                        .put("isFavorite", false))
                                }
                            }))
                    }
                })
        } ?: JSONObject.NULL

        val previewJson: Any = conversation.previewSheet?.let { sh ->
            JSONObject()
                .put("isShowing", sh.isShowing)
                .put("packId", sh.sticker.packId)
                .put("stickerId", sh.sticker.stickerId)
                .put("shownFavorite", JSONObject.NULL)
                .put("showRemoveFavoriteDialog", false)
        } ?: JSONObject.NULL

        val mgmtJson: Any = management?.let { act ->
            val st = act.viewModel.uiState
            JSONObject()
                .put("blessedPackIds", JSONArray(st.blessedPacks.map { it.id.value }))
                .put("notBlessedPackIds", JSONArray(st.notBlessedPacks.map { it.id.value }))
                .put("installedPackIds", JSONArray(st.installedPacks.map { it.id.value }))
                .put("multiSelectEnabled", st.multiSelectEnabled)
                .put("selectedPackIds", JSONArray(st.selectedPackIds.map { it.value }.sorted()))
                .put("packs", JSONArray().apply {
                    (st.blessedPacks + st.notBlessedPacks).forEach { p ->
                        put(JSONObject()
                            .put("id", p.id.value)
                            .put("title", p.record.title)
                            .put("isBlessed", p.isBlessed)
                            .put("isInstalled", p.isInstalled)
                            .put("isSelected", p.id in st.selectedPackIds)
                            .put("menuItems", JSONArray(act.menuItems(p))))
                    }
                })
                .put("dialog", act.dialog?.let { d ->
                    JSONObject().put("title", d.title).put("body", d.body).put("confirm", d.confirm)
                } ?: JSONObject.NULL)
                .put("snackbar", act.snackbar?.let { sb ->
                    JSONObject().put("message", sb.message).put("actionLabel", sb.actionLabel ?: JSONObject.NULL)
                } ?: JSONObject.NULL)
        } ?: JSONObject.NULL

        return JSONObject()
            .put("keyboard", kbJson)
            .put("preview", previewJson)
            .put("management", mgmtJson)
            .put("favoriteCount", 0)
            .put("favoriteStickers", JSONArray())
            .put("hiddenPackIds", JSONArray())
            .put("previewStickers", buildPreviewStickers())
    }

    private fun buildPreviewStickers(): JSONArray {
        val out = JSONArray()
        if (!::database.isInitialized) return out
        val seen = mutableSetOf<String>()
        val packKeyById = mutableMapOf<String, String>()
        database.table("sticker_pack").rows.forEach { row ->
            val pid = row["pack_id"] as? String
            val pkey = row["pack_key"] as? String
            if (pid != null && pkey != null) {
                packKeyById[pid] = pkey
            }
        }
        database.table("attachment").rows.forEach { row ->
            val pid = row["sticker_pack_id"] as? String ?: return@forEach
            val pkey = row["sticker_pack_key"] as? String ?: ""
            val sid = (row["sticker_id"] as? Number)?.toInt() ?: return@forEach
            val emoji = row["sticker_emoji"] as? String ?: ""
            val key = "$pid:$sid"
            if (seen.add(key)) {
                out.put(JSONObject().put("packId", pid).put("packKey", pkey).put("stickerId", sid).put("emoji", emoji))
            }
        }
        val countPerPack = mutableMapOf<String, Int>()
        database.table("sticker").rows.forEach { row ->
            if ((row["cover"] as? Number)?.toInt() == 1) return@forEach
            val pid = row["pack_id"] as? String ?: return@forEach
            val sid = (row["sticker_id"] as? Number)?.toInt() ?: return@forEach
            val count = countPerPack[pid] ?: 0
            if (count >= 2) return@forEach
            val key = "$pid:$sid"
            if (seen.add(key)) {
                countPerPack[pid] = count + 1
                val pkey = packKeyById[pid] ?: ""
                val emoji = row["emoji"] as? String ?: ""
                out.put(JSONObject().put("packId", pid).put("packKey", pkey).put("stickerId", sid).put("emoji", emoji))
            }
        }
        return out
    }

    fun effects(): JSONArray = JSONArray(log.rows.toString())

    fun invokedMethods(): JSONArray = JSONArray(trace)
}
