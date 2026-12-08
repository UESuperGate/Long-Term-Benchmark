package org.wordpress.android.ui.posts

import org.wordpress.android.fluxc.store.TaxonomyStore
import org.wordpress.android.sdk.PostModel
import org.wordpress.android.sdk.PostSyncObserver
import org.wordpress.android.sdk.SiteModel
import org.wordpress.android.sdk.TermModel

class EditPostRepository(
    private val post: PostModel,
    private val postSyncObserver: PostSyncObserver,
) {
    fun hasPost(): Boolean = true
    fun getPost(): PostModel = post

    fun updatePost(block: (PostModel) -> Unit) {
        block(post)
    }

    fun notifyTagsPersisted(tagsCsv: String) {
        postSyncObserver.onPostTagsUpdated(tagsCsv)
    }
}

class GetPostTagsUseCase {
    fun getTags(editPostRepository: EditPostRepository): String? {
        val tags = editPostRepository.getPost().tagNameList
        return if (tags.isNotEmpty()) tags.joinToString(",") else null
    }
}

class UpdatePostTagsUseCase {
    fun updateTags(selectedTags: String?, editPostRepository: EditPostRepository) {
        val list = if (!selectedTags.isNullOrEmpty()) {
            selectedTags.replace("\n", " ").split(",")
        } else {
            emptyList()
        }
        editPostRepository.updatePost { post ->
            post.tagNameList = list
        }
        editPostRepository.notifyTagsPersisted(list.joinToString(","))
    }
}

class GetCategoriesUseCase(
    private val taxonomyStore: TaxonomyStore,
) {
    fun getSiteCategories(site: SiteModel): List<TermModel> =
        taxonomyStore.getCategoriesForSite(site)

    fun fetchSiteCategories(site: SiteModel) {
        taxonomyStore.fetchCategories(site)
    }

    fun getPostCategoriesString(editPostRepository: EditPostRepository, site: SiteModel): String {
        val categories = taxonomyStore.getCategoriesForPost(editPostRepository.getPost(), site)
        return categories.joinToString(", ") { it.name }
    }
}

class DeleteCategoryUseCase(
    private val taxonomyStore: TaxonomyStore,
) {
    fun deleteCategory(category: TermModel, site: SiteModel) {
        taxonomyStore.deleteTerm(site, category)
    }
}
