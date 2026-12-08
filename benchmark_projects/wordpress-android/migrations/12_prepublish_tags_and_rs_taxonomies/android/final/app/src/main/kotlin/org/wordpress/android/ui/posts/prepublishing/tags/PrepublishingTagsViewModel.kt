package org.wordpress.android.ui.posts.prepublishing.tags

import org.wordpress.android.sdk.Cancellable
import org.wordpress.android.sdk.MainScheduler
import org.wordpress.android.ui.posts.EditPostRepository
import org.wordpress.android.ui.posts.GetPostTagsUseCase
import org.wordpress.android.ui.posts.UpdatePostTagsUseCase
import java.util.Locale

data class PrepublishingTagsUiState(
    val selectedTags: List<String> = emptyList(),
    val suggestions: List<String> = emptyList(),
)

class PrepublishingTagsViewModel(
    private val getPostTagsUseCase: GetPostTagsUseCase,
    private val updatePostTagsUseCase: UpdatePostTagsUseCase,
    private val mainScheduler: MainScheduler,
) {
    private var isStarted = false
    private lateinit var editPostRepository: EditPostRepository

    private var allTags: List<String> = emptyList()
    var currentFilter: String = ""
        private set
    private var initialTags: List<String> = emptyList()
    private val selectedTags: MutableList<String> = mutableListOf()
    private var persistJob: Cancellable? = null
    private var pendingWrite = false

    var uiState: PrepublishingTagsUiState = PrepublishingTagsUiState()
        private set

    var onNavigateToHome: (() -> Unit)? = null

    fun start(editPostRepository: EditPostRepository, siteTags: List<String> = emptyList()) {
        this.editPostRepository = editPostRepository
        this.allTags = siteTags

        if (isStarted) {
            updateUiState()
            return
        }
        isStarted = true

        val rawTags = parseTags(getPostTagsUseCase.getTags(editPostRepository))
        initialTags = rawTags.distinctBy { it.lowercase(Locale.getDefault()) }
        selectedTags.clear()
        selectedTags.addAll(initialTags)

        if (rawTags.size != initialTags.size) {
            persistAndRefresh()
        } else {
            updateUiState()
        }
    }

    fun onSiteTagsChanged(siteTags: List<String>) {
        allTags = siteTags
        updateUiState()
    }

    /** Mirrors PrepublishingTagsScreen.kt input splitting on comma/newline. */
    fun onRawTextInput(rawText: String) {
        if (rawText.contains(",") || rawText.contains("\n")) {
            val parts = rawText.split(",", "\n")
            for (i in 0 until parts.size - 1) {
                val cleaned = parts[i].trim()
                if (cleaned.isNotEmpty()) {
                    onTagAdded(cleaned)
                }
            }
            onInputChanged(parts.last())
        } else {
            onInputChanged(rawText)
        }
    }

    fun onInputChanged(input: String) {
        currentFilter = input.trim()
        updateUiState()
    }

    fun onTagAdded(tag: String) {
        val cleaned = tag.trim()
        currentFilter = ""
        if (cleaned.isEmpty() || selectedTags.any { it.equals(cleaned, ignoreCase = true) }) {
            updateUiState()
            return
        }
        selectedTags.add(cleaned)
        persistAndRefresh()
    }

    fun onTagRemoved(tag: String) {
        val removed = selectedTags.removeAll { it.equals(tag, ignoreCase = true) }
        if (removed) persistAndRefresh()
    }

    fun onLastTagRemoved() {
        if (selectedTags.isNotEmpty()) {
            selectedTags.removeAt(selectedTags.size - 1)
            persistAndRefresh()
        }
    }

    fun commitPendingTag() {
        onTagAdded(currentFilter)
    }

    fun onBackButtonClicked() {
        flushPendingTags()
        onNavigateToHome?.invoke()
    }

    fun wereTagsChanged(): Boolean = selectedTags.toSet() != initialTags.toSet()

    private fun persistAndRefresh() {
        updateUiState()
        pendingWrite = true
        persistJob?.cancel()
        persistJob = mainScheduler.postDelayed(PERSIST_THROTTLE_DELAY_MS) {
            writePendingTags()
        }
    }

    private fun flushPendingTags() {
        persistJob?.cancel()
        writePendingTags()
    }

    private fun writePendingTags() {
        if (!pendingWrite) return
        pendingWrite = false
        updatePostTagsUseCase.updateTags(selectedTags.joinToString(SEPARATOR), editPostRepository)
    }

    fun onCleared() {
        commitPendingTag()
        flushPendingTags()
    }

    private fun updateUiState() {
        uiState = PrepublishingTagsUiState(
            selectedTags = selectedTags.toList(),
            suggestions = computeSuggestions(),
        )
    }

    private fun computeSuggestions(): List<String> {
        val filter = currentFilter.lowercase(Locale.getDefault())
        return allTags.filter { tagName ->
            selectedTags.none { it.equals(tagName, ignoreCase = true) } &&
                (filter.isEmpty() || tagName.lowercase(Locale.getDefault()).contains(filter))
        }.distinctBy { it.lowercase(Locale.getDefault()) }
    }

    private fun parseTags(tags: String?): List<String> {
        if (tags.isNullOrEmpty()) return emptyList()
        return tags.split(SEPARATOR).map { it.trim() }.filter { it.isNotEmpty() }
    }

    companion object {
        private const val SEPARATOR = ","
        private const val PERSIST_THROTTLE_DELAY_MS = 500L
    }
}
