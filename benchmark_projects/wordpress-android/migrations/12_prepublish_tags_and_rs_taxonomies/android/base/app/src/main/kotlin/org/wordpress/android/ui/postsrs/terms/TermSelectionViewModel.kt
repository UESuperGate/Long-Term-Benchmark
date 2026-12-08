package org.wordpress.android.ui.postsrs.terms

import org.wordpress.android.sdk.AnyTerm
import org.wordpress.android.sdk.Cancellable
import org.wordpress.android.sdk.MainScheduler
import org.wordpress.android.sdk.NetworkUtilsWrapper
import org.wordpress.android.sdk.SiteModel
import org.wordpress.android.sdk.TermEndpointType
import org.wordpress.android.sdk.TermListParams
import org.wordpress.android.ui.postsrs.data.PostRsRestClient

class TermSelectionViewModel(
    private val isCategories: Boolean,
    private val initialSelectedIds: List<Long>,
    private val site: SiteModel?,
    private val restClient: PostRsRestClient,
    private val networkUtilsWrapper: NetworkUtilsWrapper,
    private val mainScheduler: MainScheduler,
    private val onEvent: (TermSelectionEvent) -> Unit,
) {
    val endpointType: TermEndpointType =
        if (isCategories) TermEndpointType.CATEGORIES else TermEndpointType.TAGS

    var uiState = TermSelectionUiState(isHierarchical = isCategories)
        private set

    private val loadedTerms = mutableListOf<AnyTerm>()
    private var nextPageParams: TermListParams? = null
    private val selectedIds = initialSelectedIds.toMutableList()
    private var searchJob: Cancellable? = null

    val currentSelectedIds: List<Long>
        get() = selectedIds.toList()

    init {
        if (site == null) {
            onEvent(TermSelectionEvent.ShowSnackbar("blog_not_found"))
            onEvent(TermSelectionEvent.Finish)
        } else {
            loadFirstPage()
        }
    }

    fun retry() {
        loadFirstPage()
    }

    fun onTermToggled(id: Long) {
        if (!selectedIds.remove(id)) {
            selectedIds.add(id)
        }
        rebuildUi()
    }

    fun onSearchQueryChanged(query: String) {
        uiState = uiState.copy(searchQuery = query)
        searchJob?.cancel()
        val trimmed = query.trim()
        if (trimmed.isNotEmpty() && trimmed.length < MIN_SEARCH_QUERY_LENGTH) {
            return
        }
        searchJob = mainScheduler.postDelayed(SEARCH_DEBOUNCE_MS) {
            uiState = uiState.copy(isSearching = true)
            loadFirstPage(showLoading = false)
        }
    }

    fun onLoadMore() {
        val currentSite = site ?: return
        val params = nextPageParams ?: return
        if (!uiState.isLoadingMore) {
            uiState = uiState.copy(isLoadingMore = true)
            fetchPage(currentSite, search = null, params = params, append = true)
        }
    }

    fun onAddTermClicked() {
        val parentOptions = if (isCategories) loadedTerms.map { ParentOption(it.id, it.name) } else emptyList()
        uiState = uiState.copy(showAddDialog = true, parentOptions = parentOptions)
    }

    fun onAddDialogDismissed() {
        uiState = uiState.copy(showAddDialog = false)
    }

    fun onAddTermConfirmed(name: String, parentId: Long?) {
        val currentSite = site ?: return
        uiState = uiState.copy(showAddDialog = false, isCreating = true)
        restClient.createTerm(currentSite, endpointType, name, parentId) { newId ->
            if (newId != null) {
                if (newId !in selectedIds) selectedIds.add(newId)
                loadFirstPage(showLoading = false)
            } else {
                onEvent(TermSelectionEvent.ShowSnackbar("post_rs_settings_term_create_error"))
                uiState = uiState.copy(isCreating = false)
            }
        }
    }

    fun onSaveClicked() {
        onEvent(TermSelectionEvent.FinishWithSelection(selectedIds.toList()))
    }

    fun onBackClicked() {
        onEvent(TermSelectionEvent.Finish)
    }

    private fun loadFirstPage(showLoading: Boolean = true) {
        val currentSite = site ?: return
        if (showLoading) {
            if (!networkUtilsWrapper.isNetworkAvailable()) {
                uiState = TermSelectionUiState(
                    isLoading = false,
                    isHierarchical = isCategories,
                    error = "error_generic_network",
                )
                return
            }
            uiState = uiState.copy(isLoading = true, error = null)
        }
        val search = uiState.searchQuery.trim().ifEmpty { null }
        // 27.1 bug: fetches only the first page and does not cancel in-flight loads
        fetchPage(currentSite, search = search, params = null, append = false)
    }

    private fun fetchPage(
        site: SiteModel,
        search: String?,
        params: TermListParams?,
        append: Boolean,
    ) {
        restClient.fetchTermsPage(
            site = site,
            endpointType = endpointType,
            search = search,
            nextPageParams = params,
            onSuccess = { result ->
                if (append) {
                    loadedTerms.addAll(result.terms)
                } else {
                    loadedTerms.clear()
                    loadedTerms.addAll(result.terms)
                }
                nextPageParams = result.nextPageParams
                uiState = uiState.copy(
                    isLoading = false,
                    isSearching = false,
                    isLoadingMore = false,
                    isCreating = false,
                    canLoadMore = result.nextPageParams != null,
                    error = null,
                )
                rebuildUi()
            },
            onError = {
                if (append) {
                    uiState = uiState.copy(isSearching = false, isLoadingMore = false)
                    onEvent(TermSelectionEvent.ShowSnackbar("request_failed_message"))
                } else {
                    uiState = uiState.copy(
                        isLoading = false,
                        isSearching = false,
                        isCreating = false,
                        error = "request_failed_message",
                    )
                }
            },
        )
    }

    private fun rebuildUi() {
        val hasSearchQuery = uiState.searchQuery.trim().isNotEmpty()
        val terms = if (isCategories && !hasSearchQuery) sortByHierarchy(loadedTerms) else loadedTerms.toList()
        val termsById = loadedTerms.associateBy { it.id }
        val selectable = terms.map { term ->
            SelectableTerm(
                id = term.id,
                name = term.name,
                level = if (isCategories && !hasSearchQuery) getIndentation(termsById, term) else 0,
                isSelected = term.id in selectedIds,
            )
        }
        val hasChanges = selectedIds.toSet() != initialSelectedIds.toSet()
        uiState = uiState.copy(terms = selectable, hasChanges = hasChanges)
    }

    private fun sortByHierarchy(terms: List<AnyTerm>): List<AnyTerm> {
        val result = mutableListOf<AnyTerm>()
        val termsById = terms.associateBy { it.id }
        val visited = mutableSetOf<Long>()
        fun addWithChildren(term: AnyTerm) {
            if (!visited.add(term.id)) return
            result.add(term)
            terms.filter { it.parent == term.id }
                .sortedBy { it.name.lowercase() }
                .forEach { addWithChildren(it) }
        }
        terms.filter { it.parent == 0L || it.parent == null || termsById[it.parent] == null }
            .sortedBy { it.name.lowercase() }
            .forEach { addWithChildren(it) }
        return result
    }

    private fun getIndentation(termsById: Map<Long, AnyTerm>, term: AnyTerm): Int {
        var level = 0
        var parentId = term.parent
        while (parentId != null && parentId > 0L) {
            val parent = termsById[parentId] ?: break
            level++
            parentId = parent.parent
        }
        return level
    }

    companion object {
        private const val SEARCH_DEBOUNCE_MS = 500L
        private const val MIN_SEARCH_QUERY_LENGTH = 3
    }
}
