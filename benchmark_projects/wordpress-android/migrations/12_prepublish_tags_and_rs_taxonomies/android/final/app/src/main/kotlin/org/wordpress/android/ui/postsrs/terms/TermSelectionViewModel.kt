package org.wordpress.android.ui.postsrs.terms

import org.wordpress.android.sdk.AnyTerm
import org.wordpress.android.sdk.Cancellable
import org.wordpress.android.sdk.MainScheduler
import org.wordpress.android.sdk.NetworkUtilsWrapper
import org.wordpress.android.sdk.SiteModel
import org.wordpress.android.sdk.TermEndpointType
import org.wordpress.android.sdk.TermListParams
import org.wordpress.android.ui.rs.data.RsSiteRestClient

class TermSelectionViewModel(
    private val isCategories: Boolean,
    private val initialSelectedIds: List<Long>,
    private val site: SiteModel?,
    private val restClient: RsSiteRestClient,
    private val networkUtilsWrapper: NetworkUtilsWrapper,
    private val mainScheduler: MainScheduler,
    private val onEvent: (TermSelectionEvent) -> Unit,
) {
    val endpointType: TermEndpointType =
        if (isCategories) TermEndpointType.CATEGORIES else TermEndpointType.TAGS

    var uiState = TermSelectionUiState(isHierarchical = isCategories)
        private set

    private val loadedTerms = mutableListOf<AnyTerm>()
    private val selectedIds = initialSelectedIds.toMutableList()
    private var searchJob: Cancellable? = null
    private var loadJob: Cancellable? = null
    private var loadGeneration = 0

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
                handleCreateTermError()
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
        loadJob?.cancel()
        val generation = ++loadGeneration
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
        loadedTerms.clear()
        val search = uiState.searchQuery.trim().ifEmpty { null }
        fetchAllPages(currentSite, search, nextPageParams = null, generation = generation)
    }

    private fun fetchAllPages(
        site: SiteModel,
        search: String?,
        nextPageParams: TermListParams?,
        generation: Int,
    ) {
        loadJob = restClient.fetchTermsPage(
            site = site,
            endpointType = endpointType,
            search = search,
            nextPageParams = nextPageParams,
            onSuccess = { result ->
                if (generation != loadGeneration) return@fetchTermsPage
                loadedTerms.addAll(result.terms)
                val next = result.nextPageParams
                if (next != null) {
                    fetchAllPages(site, search, next, generation)
                } else {
                    finishLoadSuccess()
                }
            },
            onError = {
                if (generation != loadGeneration) return@fetchTermsPage
                if (loadedTerms.isEmpty()) {
                    uiState = uiState.copy(
                        isLoading = false,
                        isSearching = false,
                        isCreating = false,
                        error = "request_failed_message",
                    )
                } else {
                    // Keep the pages already fetched, but tell the user the list is incomplete.
                    onEvent(TermSelectionEvent.ShowSnackbar("request_failed_message"))
                    finishLoadSuccess()
                }
            },
        )
    }

    private fun finishLoadSuccess() {
        uiState = uiState.copy(
            isLoading = false,
            isSearching = false,
            isCreating = false,
            error = null,
        )
        rebuildUi()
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

    private fun handleCreateTermError() {
        onEvent(TermSelectionEvent.ShowSnackbar("post_rs_settings_term_create_error"))
        uiState = uiState.copy(isCreating = false)
    }

    companion object {
        private const val SEARCH_DEBOUNCE_MS = 500L
        private const val MIN_SEARCH_QUERY_LENGTH = 3
    }
}
