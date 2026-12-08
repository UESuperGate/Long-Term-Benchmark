package org.wordpress.android.benchmark

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject
import org.wordpress.android.benchmark.sdk.EffectLog
import org.wordpress.android.benchmark.sdk.FixtureServer
import org.wordpress.android.fluxc.network.rest.wpapi.taxonomy.TaxonomyRsApiRestClient
import org.wordpress.android.fluxc.store.TaxonomyStore
import org.wordpress.android.sdk.OnTaxonomyChanged
import org.wordpress.android.sdk.PostModel
import org.wordpress.android.sdk.SiteModel
import org.wordpress.android.sdk.TaxonomyAction
import org.wordpress.android.sdk.TaxonomySubscriber
import org.wordpress.android.sdk.TermModel
import org.wordpress.android.sdk.WpRequestResult
import org.wordpress.android.ui.posts.DeleteCategoryUseCase
import org.wordpress.android.ui.posts.EditPostRepository
import org.wordpress.android.ui.posts.GetCategoriesUseCase
import org.wordpress.android.ui.posts.GetPostTagsUseCase
import org.wordpress.android.ui.posts.UpdatePostTagsUseCase
import org.wordpress.android.ui.posts.prepublishing.PrepublishingScreen
import org.wordpress.android.ui.posts.prepublishing.PrepublishingViewModel
import org.wordpress.android.ui.posts.prepublishing.home.PrepublishingHomeViewModel
import org.wordpress.android.ui.posts.prepublishing.tags.PrepublishingTagsViewModel
import org.wordpress.android.ui.postsrs.terms.TermSelectionEvent
import org.wordpress.android.ui.postsrs.terms.TermSelectionViewModel
import org.wordpress.android.ui.prefs.SiteSettingsTagListController
import org.wordpress.android.ui.prefs.categories.detail.CategoryDetailViewModel
import org.wordpress.android.ui.prefs.categories.list.CategoriesListViewModel
import org.wordpress.android.ui.rs.data.RsSiteRestClient
import org.wordpress.android.ui.taxonomies.TermsViewModel

class PrepublishTagsOwner(@Suppress("unused") private val context: Context) {
    private val log = EffectLog()
    private val trace = mutableListOf<String>()

    private lateinit var server: FixtureServer
    private lateinit var restClient: TaxonomyRsApiRestClient
    private lateinit var taxonomyStore: TaxonomyStore
    private lateinit var rsSiteRestClient: RsSiteRestClient
    private lateinit var editPostRepository: EditPostRepository
    private lateinit var getPostTagsUseCase: GetPostTagsUseCase
    private lateinit var updatePostTagsUseCase: UpdatePostTagsUseCase
    private lateinit var getCategoriesUseCase: GetCategoriesUseCase
    private lateinit var deleteCategoryUseCase: DeleteCategoryUseCase
    private lateinit var termsViewModel: TermsViewModel

    private val sitesById = mutableMapOf<Int, SiteModel>()
    private var defaultSiteId = 1
    private lateinit var post: PostModel
    private var isPostSynced = false

    private var categoriesListVm: CategoriesListViewModel? = null
    private var categoryDetailVm: CategoryDetailViewModel? = null
    private var tagsSettingsCtrl: SiteSettingsTagListController? = null
    private var termPickerVm: TermSelectionViewModel? = null
    private var prepublishingVm: PrepublishingViewModel? = null
    private var prepublishingHomeVm: PrepublishingHomeViewModel? = null
    private var prepublishingTagsVm: PrepublishingTagsViewModel? = null
    private var tagsSiteSubscriber: TaxonomySubscriber? = null
    private var lastSavedSelection: List<Long> = emptyList()
    private var pickerIsCategories = true

    fun mount(given: JSONObject) {
        trace += "PrepublishTagsOwner.mount"
        server = FixtureServer(given, log)
        restClient = TaxonomyRsApiRestClient(server, server)
        taxonomyStore = TaxonomyStore(server, restClient, server)
        rsSiteRestClient = RsSiteRestClient(server)
        getPostTagsUseCase = GetPostTagsUseCase()
        updatePostTagsUseCase = UpdatePostTagsUseCase()
        getCategoriesUseCase = GetCategoriesUseCase(taxonomyStore)
        deleteCategoryUseCase = DeleteCategoryUseCase(taxonomyStore)
        termsViewModel = TermsViewModel(server, server)

        sitesById.clear()
        val mainSite = given.optJSONObject("site")?.let(::parseSite) ?: SiteModel()
        defaultSiteId = mainSite.id
        sitesById[mainSite.id] = mainSite
        given.optJSONArray("extraSites")?.let { arr ->
            for (i in 0 until arr.length()) {
                val extra = parseSite(arr.getJSONObject(i))
                sitesById[extra.id] = extra
            }
        }

        val postJson = given.optJSONObject("post") ?: JSONObject()
        post = PostModel(
            localPostId = postJson.optInt("localPostId", 10),
            localSiteId = postJson.optInt("localSiteId", defaultSiteId),
            remotePostId = postJson.optLong("remotePostId", 101L),
            title = postJson.optString("title", "Draft Post"),
            status = postJson.optString("status", "draft"),
            categoryIdList = jsonLongList(postJson.optJSONArray("categoryIds")),
            tagNameList = jsonStringList(postJson.optJSONArray("tagNames")),
        )
        editPostRepository = EditPostRepository(post, server)
        isPostSynced = false
    }

    private fun parseSite(json: JSONObject): SiteModel {
        val origin = when (json.optString("origin", "APP_PASSWORD")) {
            "WPCOM_REST" -> SiteModel.ORIGIN_WPCOM_REST
            "XMLRPC" -> SiteModel.ORIGIN_XMLRPC
            else -> SiteModel.ORIGIN_APP_PASSWORD
        }
        return SiteModel(
            id = json.optInt("id", 1),
            siteId = json.optLong("siteId", 1L),
            url = json.optString("url", "https://example.blog"),
            role = json.optString("role", "administrator"),
            isWpCom = json.optBoolean("isWpCom", false),
            isJetpackConnected = json.optBoolean("isJetpackConnected", false),
            origin = origin,
            apiRestUsernamePlain = json.optString("apiRestUsername").takeIf { it.isNotEmpty() },
            apiRestPasswordPlain = json.optString("apiRestPassword").takeIf { it.isNotEmpty() },
            hasCapabilityManageCategories = json.optBoolean("hasCapabilityManageCategories", true),
            hasCapabilityPublishPosts = json.optBoolean("hasCapabilityPublishPosts", true),
        )
    }

    private fun siteFor(event: JSONObject): SiteModel {
        val sid = event.optInt("siteId", defaultSiteId)
        return sitesById[sid] ?: sitesById[defaultSiteId] ?: SiteModel(id = sid)
    }

    private fun handleTagsBackNavigation() {
        val tagsVm = prepublishingTagsVm ?: return
        tagsVm.commitPendingTag()
        if (tagsVm.wereTagsChanged()) {
            server.track("EDITOR_POST_TAGS_CHANGED")
        }
        tagsVm.onBackButtonClicked()
        prepublishingHomeVm?.refreshSummary()
    }

    fun dispatch(event: JSONObject) {
        val name = event.getString("name")
        if (name == "sequence") {
            val steps = event.getJSONArray("steps")
            for (i in 0 until steps.length()) {
                dispatch(steps.getJSONObject(i))
            }
            return
        }
        trace += "PrepublishTagsOwner.$name"
        when (name) {
            "fetchTerms" -> {
                val tax = event.getString("taxonomy")
                val targetSite = siteFor(event)
                if (tax == TaxonomyStore.DEFAULT_TAXONOMY_CATEGORY) {
                    taxonomyStore.fetchCategories(targetSite)
                } else {
                    taxonomyStore.fetchTags(targetSite)
                }
            }
            "fetchTermsViaTermsViewModel" -> {
                termsViewModel.loadTerms(siteFor(event), event.getString("taxonomy"))
            }
            "createTaxonomyTerm" -> {
                val targetSite = siteFor(event)
                val tax = event.getString("taxonomy")
                val termName = if (event.has("termName")) event.getString("termName") else event.getString("name")
                val parentId = event.optLong("parentRemoteId", 0L)
                taxonomyStore.pushTerm(
                    targetSite,
                    TermModel(
                        localSiteId = targetSite.id,
                        taxonomy = tax,
                        name = termName,
                        parentRemoteId = parentId,
                    ),
                )
            }
            "openCategoriesSettings" -> {
                val targetSite = siteFor(event)
                categoriesListVm?.onCleared()
                categoriesListVm = CategoriesListViewModel(getCategoriesUseCase, server, server).also {
                    it.start(targetSite)
                }
            }
            "openCategoryDetail" -> {
                val targetSite = siteFor(event)
                categoryDetailVm?.onCleared()
                categoryDetailVm = CategoryDetailViewModel(
                    server,
                    getCategoriesUseCase,
                    deleteCategoryUseCase,
                    server,
                    targetSite,
                ).also { it.start(event.getLong("remoteTermId")) }
            }
            "deleteCategory" -> {
                val targetSite = siteFor(event)
                if (event.has("remoteTermId") && categoryDetailVm == null) {
                    categoryDetailVm = CategoryDetailViewModel(
                        server,
                        getCategoriesUseCase,
                        deleteCategoryUseCase,
                        server,
                        targetSite,
                    ).also { it.start(event.getLong("remoteTermId")) }
                }
                categoryDetailVm?.deleteCategory()
            }
            "openTagsSettings" -> {
                val targetSite = siteFor(event)
                tagsSettingsCtrl?.onCleared()
                tagsSettingsCtrl = SiteSettingsTagListController(taxonomyStore, server, server).also {
                    it.start(targetSite)
                }
            }
            "deleteTag" -> {
                tagsSettingsCtrl?.deleteTag(event.getLong("remoteTermId"))
            }
            "openTermPicker" -> {
                val targetSite = siteFor(event)
                pickerIsCategories = event.optBoolean("isCategories", true)
                val selectedIds = jsonLongList(event.optJSONArray("selectedIds"))
                termPickerVm = TermSelectionViewModel(
                    isCategories = pickerIsCategories,
                    initialSelectedIds = selectedIds,
                    site = targetSite,
                    restClient = rsSiteRestClient,
                    networkUtilsWrapper = server,
                    mainScheduler = server,
                    onEvent = { ev ->
                        when (ev) {
                            is TermSelectionEvent.FinishWithSelection -> {
                                lastSavedSelection = ev.selectedIds
                                log.emit("finishWithSelection", "selectedIds" to JSONArray(ev.selectedIds))
                            }
                            is TermSelectionEvent.ShowSnackbar -> server.showSnackbar(ev.message)
                            is TermSelectionEvent.Finish -> Unit
                        }
                    },
                )
            }
            "pickerToggleTerm" -> termPickerVm?.onTermToggled(event.getLong("termId"))
            "pickerSearch" -> termPickerVm?.onSearchQueryChanged(event.getString("query"))
            "pickerRetry" -> termPickerVm?.retry()
            "pickerLoadMore" -> Unit
            "pickerOpenAddDialog" -> termPickerVm?.onAddTermClicked()
            "pickerConfirmAddTerm" -> {
                val parentId = if (event.has("parentId") && !event.isNull("parentId")) event.getLong("parentId") else null
                val termName = if (event.has("termName")) event.getString("termName") else event.getString("name")
                termPickerVm?.onAddTermConfirmed(termName, parentId)
            }
            "pickerSave" -> termPickerVm?.onSaveClicked()
            "applyPickerSelectionToPost" -> {
                if (pickerIsCategories) {
                    post.categoryIdList = lastSavedSelection.toList()
                } else {
                    post.tagIdList = lastSavedSelection.toList()
                }
                prepublishingHomeVm?.refreshSummary()
                if (event.optBoolean("syncRemote", false)) {
                    syncPostToServer()
                }
            }
            "openPrepublish" -> {
                val targetSite = siteFor(event)
                prepublishingVm = PrepublishingViewModel(taxonomyStore).also { vm ->
                    vm.onTriggerDeviceBack = { screen ->
                        if (screen == PrepublishingScreen.TAGS) {
                            handleTagsBackNavigation()
                        }
                    }
                    vm.start(targetSite)
                }
                prepublishingHomeVm = PrepublishingHomeViewModel(
                    getPostTagsUseCase,
                    getCategoriesUseCase,
                    server,
                ).also { it.start(editPostRepository, targetSite) }
            }
            "prepublishOpenTags" -> {
                val targetSite = siteFor(event)
                prepublishingVm?.navigateTo(PrepublishingScreen.TAGS)
                val siteTags = taxonomyStore.getTagsForSite(targetSite).map { it.name }
                prepublishingTagsVm = PrepublishingTagsViewModel(
                    getPostTagsUseCase,
                    updatePostTagsUseCase,
                    server,
                ).also { vm ->
                    vm.onNavigateToHome = {
                        prepublishingVm?.onBackClicked()
                        prepublishingHomeVm?.refreshSummary()
                    }
                    vm.start(editPostRepository, siteTags)
                    tagsSiteSubscriber?.let { server.unregister(it) }
                    tagsSiteSubscriber = object : TaxonomySubscriber {
                        override fun onTaxonomyChanged(event: OnTaxonomyChanged) {
                            if (event.causeOfChange == TaxonomyAction.FETCH_TAGS && !event.isError) {
                                vm.onSiteTagsChanged(taxonomyStore.getTagsForSite(targetSite).map { it.name })
                            }
                        }
                    }.also { server.register(it) }
                }
            }
            "prepublishTagsTypeInput" -> prepublishingTagsVm?.onRawTextInput(event.getString("text"))
            "prepublishTagsAddTag" -> prepublishingTagsVm?.onTagAdded(event.getString("tag"))
            "prepublishTagsRemoveTag" -> prepublishingTagsVm?.onTagRemoved(event.getString("tag"))
            "prepublishTagsBackspace" -> prepublishingTagsVm?.onLastTagRemoved()
            "prepublishTagsToolbarBack" -> handleTagsBackNavigation()
            "prepublishDeviceBack" -> prepublishingVm?.onDeviceBackPressed()
            "prepublishDragDismiss" -> {
                prepublishingTagsVm?.onCleared()
                prepublishingVm?.onCloseClicked()
                prepublishingHomeVm?.refreshSummary()
            }
            "prepublishPublish" -> {
                prepublishingHomeVm?.onPublishClicked {
                    post.status = "publish"
                    syncPostToServer()
                    prepublishingVm?.onCloseClicked()
                }
            }
            "syncPostToServer" -> syncPostToServer()
            "serverRespond" -> server.respond(event.optInt("index", 0))
            "serverRespondAll" -> server.respondAll()
            "serverConfigure" -> server.configure(event)
            "networkChanged" -> server.setNetwork(event.getBoolean("available"))
            "clockAdvance" -> server.advance(event.getLong("ms"))
            else -> throw IllegalArgumentException("Unsupported event: $name")
        }
    }

    private fun syncPostToServer() {
        val targetSite = sitesById[post.localSiteId] ?: sitesById[defaultSiteId] ?: SiteModel()
        server.updatePost(
            targetSite,
            post.remotePostId,
            post.categoryIdList,
            post.tagIdList,
            post.tagNameList,
            post.status,
        ) { res ->
            isPostSynced = res is WpRequestResult.Success
        }
    }

    fun snapshot(): JSONObject {
        val termsArr = JSONArray()
        taxonomyStore.getAllTerms().forEach { t ->
            termsArr.put(
                JSONObject()
                    .put("localId", t.id)
                    .put("localSiteId", t.localSiteId)
                    .put("remoteTermId", t.remoteTermId)
                    .put("taxonomy", t.taxonomy)
                    .put("name", t.name)
                    .put("parentRemoteId", t.parentRemoteId)
            )
        }
        val taxStoreJson = JSONObject()
            .put("terms", termsArr)
            .put("lastFetchError", taxonomyStore.lastFetchError?.let {
                JSONObject().put("type", it.type.name).put("message", it.message)
            } ?: JSONObject.NULL)
            .put("lastDeleteError", taxonomyStore.lastDeleteError?.let {
                JSONObject().put("type", it.type.name).put("message", it.message)
            } ?: JSONObject.NULL)

        val catsJson = JSONObject()
            .put("status", (categoriesListVm?.status?.name ?: "IDLE"))
            .put("categoryIds", JSONArray(categoriesListVm?.categories?.map { it.remoteTermId } ?: emptyList<Long>()))
            .put("categoryNames", JSONArray(categoriesListVm?.categories?.map { it.name } ?: emptyList<String>()))
            .put("detailActive", categoryDetailVm != null)
            .put("deleteStatus", (categoryDetailVm?.deleteStatus?.name ?: "IDLE"))
            .put("deleteMessage", categoryDetailVm?.deleteMessage ?: JSONObject.NULL)

        val tagsSettingsJson = JSONObject()
            .put("isDeleting", tagsSettingsCtrl?.isDeleting ?: false)
            .put("tagIds", JSONArray(tagsSettingsCtrl?.tags?.map { it.remoteTermId } ?: emptyList<Long>()))
            .put("tagNames", JSONArray(tagsSettingsCtrl?.tags?.map { it.name } ?: emptyList<String>()))
            .put("lastError", tagsSettingsCtrl?.lastError ?: JSONObject.NULL)

        val pickerJson = termPickerVm?.uiState?.let { st ->
            val itemsArr = JSONArray()
            st.terms.forEach { item ->
                itemsArr.put(
                    JSONObject()
                        .put("id", item.id)
                        .put("name", item.name)
                        .put("level", item.level)
                        .put("isSelected", item.isSelected)
                )
            }
            val parentsArr = JSONArray()
            st.parentOptions.forEach { opt ->
                parentsArr.put(JSONObject().put("id", opt.id).put("name", opt.name))
            }
            JSONObject()
                .put("isLoading", st.isLoading)
                .put("isSearching", st.isSearching)
                .put("isCreating", st.isCreating)
                .put("showAddDialog", st.showAddDialog)
                .put("parentOptions", parentsArr)
                .put("error", st.error ?: JSONObject.NULL)
                .put("searchQuery", st.searchQuery)
                .put("hasChanges", st.hasChanges)
                .put("selectedIds", JSONArray(termPickerVm?.currentSelectedIds ?: emptyList<Long>()))
                .put("terms", itemsArr)
        } ?: JSONObject.NULL

        val tagsScreenJson = prepublishingTagsVm?.let { vm ->
            JSONObject()
                .put("selectedTags", JSONArray(vm.uiState.selectedTags))
                .put("suggestions", JSONArray(vm.uiState.suggestions))
                .put("currentFilter", vm.currentFilter)
                .put("wereTagsChanged", vm.wereTagsChanged())
        } ?: JSONObject.NULL

        val prepublishJson = JSONObject()
            .put("currentScreen", prepublishingVm?.currentScreen?.name ?: JSONObject.NULL)
            .put("homeTagsSummary", prepublishingHomeVm?.tagsSummary ?: JSONObject.NULL)
            .put("homeCategoriesSummary", prepublishingHomeVm?.categoriesSummary ?: JSONObject.NULL)
            .put("tagsScreen", tagsScreenJson)

        val postJson = JSONObject()
            .put("localPostId", post.localPostId)
            .put("remotePostId", post.remotePostId)
            .put("status", post.status)
            .put("categoryIds", JSONArray(post.categoryIdList))
            .put("tagNames", JSONArray(post.tagNameList))
            .put("isSynced", isPostSynced)

        return JSONObject()
            .put("taxonomyStore", taxStoreJson)
            .put("categoriesSettings", catsJson)
            .put("tagsSettings", tagsSettingsJson)
            .put("termPicker", pickerJson)
            .put("prepublish", prepublishJson)
            .put("post", postJson)
    }

    fun effects(): JSONArray = JSONArray(log.rows.toString())

    fun invokedMethods(): JSONArray = JSONArray(trace)

    private fun jsonLongList(arr: JSONArray?): List<Long> {
        if (arr == null) return emptyList()
        return (0 until arr.length()).map { arr.getLong(it) }
    }

    private fun jsonStringList(arr: JSONArray?): List<String> {
        if (arr == null) return emptyList()
        return (0 until arr.length()).map { arr.getString(it) }
    }
}
