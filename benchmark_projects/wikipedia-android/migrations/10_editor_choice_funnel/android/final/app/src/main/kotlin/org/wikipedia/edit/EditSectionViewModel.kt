/*
 * Port of edit/EditSectionViewModel.kt (r/50610). Coroutines are replaced by callbacks on the main thread; `delay`
 * uses the MainScheduler leaf. SavedStateHandle extras are passed to the constructor.
 */
package org.wikipedia.edit

import org.wikipedia.WikipediaApp
import org.wikipedia.page.PageTitle
import org.wikipedia.sdk.EditResponse
import org.wikipedia.util.MutableStateFlow
import org.wikipedia.util.Resource

class EditSectionViewModel(
    var pageTitle: PageTitle,
    var invokeSource: String,
    var sectionID: Int,
    var sectionAnchor: String?,
    var textToHighlight: String?
) {
    var sectionWikitext: String? = null
    var sectionWikitextOriginal: String? = null
    var editingAllowed = false
    var editCount = 0

    // Current revision of the article, to be passed back to the server to detect possible edit conflicts.
    private var currentRevision: Long = 0

    val fetchSectionTextState = MutableStateFlow<Resource<String?>>(Resource())
    val postEditState = MutableStateFlow<Resource<EditResponse>>(Resource())
    val waitForRevisionState = MutableStateFlow<Resource<Long>>(Resource())

    init {
        fetchSectionText()
    }

    fun fetchSectionText() {
        fetchSectionTextState.value = Resource.Loading()
        WikipediaApp.instance.service.getWikiTextForSectionWithInfo(pageTitle.prefixedText, if (sectionID >= 0) sectionID else null) { result ->
            result.onFailure { fetchSectionTextState.value = Resource.Error(it) }
            result.onSuccess { infoResponse ->
                editCount = infoResponse.userEditCount ?: 0
                pageTitle = PageTitle(infoResponse.title, pageTitle.wikiSite)
                sectionWikitext = infoResponse.wikitext
                sectionWikitextOriginal = sectionWikitext
                currentRevision = infoResponse.revId

                val editError = infoResponse.editError
                if (editError == null) {
                    editingAllowed = true
                }
                fetchSectionTextState.value = Resource.Success(editError)
            }
        }
    }

    fun postEdit(summaryText: String, editSectionText: String) {
        postEditState.value = Resource.Loading()
        WikipediaApp.instance.service.postEditSubmit(
            title = pageTitle.prefixedText,
            section = if (sectionID >= 0) sectionID.toString() else null,
            summary = summaryText,
            text = editSectionText,
            baseRevId = currentRevision
        ) { result ->
            result.onFailure { postEditState.value = Resource.Error(it) }
            result.onSuccess { postEditState.value = Resource.Success(it) }
        }
    }

    fun waitForRevisionUpdate(newRevision: Long) {
        retryUntilNewRevision(pageTitle, newRevision) { result ->
            result.onSuccess { waitForRevisionState.value = Resource.Success(it) }
            result.onFailure { waitForRevisionState.value = Resource.Success(newRevision) }
        }
    }

    companion object {
        /**
         * `suspend fun retryUntilNewRevision(pageTitle, newRevision, maxRetries = 10): Long`. Calls [onDone] with the last
         * revision seen, or with the failure of a summary request.
         */
        fun retryUntilNewRevision(pageTitle: PageTitle, newRevision: Long, maxRetries: Int = 10, onDone: (Result<Long>) -> Unit) {
            // Implement a retry mechanism to wait for the revision to be available.
            val app = WikipediaApp.instance
            var retry = 0
            fun attempt(revision: Long) {
                if (revision >= newRevision || retry >= maxRetries) {
                    onDone(Result.success(revision))
                    return
                }
                app.mainScheduler.postDelayed(2000) {
                    app.service.getPageSummary(pageTitle.prefixedText, forceNetwork = true) { response ->
                        response.onFailure { onDone(Result.failure(it)) }
                        response.onSuccess {
                            retry++
                            attempt(it.revision)
                        }
                    }
                }
            }
            attempt(-1L)
        }
    }
}

class MwException(val code: String, val info: String?) : Exception("$code: $info")
