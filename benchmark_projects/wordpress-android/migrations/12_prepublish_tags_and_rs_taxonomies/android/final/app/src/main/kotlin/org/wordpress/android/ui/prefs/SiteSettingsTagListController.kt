package org.wordpress.android.ui.prefs

import org.wordpress.android.fluxc.store.TaxonomyStore
import org.wordpress.android.sdk.Dispatcher
import org.wordpress.android.sdk.OnTaxonomyChanged
import org.wordpress.android.sdk.SiteModel
import org.wordpress.android.sdk.TaxonomyAction
import org.wordpress.android.sdk.TaxonomySubscriber
import org.wordpress.android.sdk.TermModel
import org.wordpress.android.sdk.ToastRouter

class SiteSettingsTagListController(
    private val taxonomyStore: TaxonomyStore,
    private val dispatcher: Dispatcher,
    private val toastRouter: ToastRouter,
) : TaxonomySubscriber {
    private lateinit var site: SiteModel
    var isDeleting: Boolean = false
        private set
    var tags: List<TermModel> = emptyList()
        private set
    var lastError: String? = null
        private set

    init {
        dispatcher.register(this)
    }

    fun onCleared() {
        dispatcher.unregister(this)
    }

    fun start(site: SiteModel) {
        this.site = site
        loadTags()
        taxonomyStore.fetchTags(site)
    }

    fun deleteTag(remoteTermId: Long) {
        val target = tags.firstOrNull { it.remoteTermId == remoteTermId } ?: return
        isDeleting = true
        lastError = null
        taxonomyStore.deleteTerm(site, target)
    }

    override fun onTaxonomyChanged(event: OnTaxonomyChanged) {
        when (event.causeOfChange) {
            TaxonomyAction.FETCH_TAGS -> {
                if (!event.isError) loadTags()
            }
            TaxonomyAction.REMOVE_TERM -> {
                isDeleting = false
                if (event.isError) {
                    lastError = "deleting_tag_failed"
                    toastRouter.showToast("deleting_tag_failed")
                } else {
                    lastError = null
                    loadTags()
                }
            }
            TaxonomyAction.UPDATE_TERM -> {
                isDeleting = false
                if (!event.isError) {
                    loadTags()
                }
            }
            else -> Unit
        }
    }

    private fun loadTags() {
        tags = taxonomyStore.getTagsForSite(site).sortedBy { it.name.lowercase() }
    }
}
