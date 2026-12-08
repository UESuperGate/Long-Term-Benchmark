/*
 * Focused port of ui/postsrs/PostRsListTab.kt (WordPress Android 27.0).
 */
package org.wordpress.android.ui.postsrs

import org.wordpress.android.sdk.RsPostStatus
import org.wordpress.android.sdk.WpApiParamOrder

enum class PostRsListTab(
    val labelKey: String,
    val emptyMessageKey: String,
    val statuses: List<RsPostStatus>,
    val order: WpApiParamOrder,
) {
    PUBLISHED(
        labelKey = "post_list_tab_published_posts",
        emptyMessageKey = "posts_published_empty",
        statuses = listOf(RsPostStatus.Publish, RsPostStatus.Private),
        order = WpApiParamOrder.DESC,
    ),
    DRAFTS(
        labelKey = "post_list_tab_drafts",
        emptyMessageKey = "posts_draft_empty",
        statuses = listOf(RsPostStatus.Draft, RsPostStatus.Pending),
        order = WpApiParamOrder.DESC,
    ),
    SCHEDULED(
        labelKey = "post_list_tab_scheduled_posts",
        emptyMessageKey = "posts_scheduled_empty",
        statuses = listOf(RsPostStatus.Future),
        order = WpApiParamOrder.ASC,
    ),
    TRASHED(
        labelKey = "post_list_tab_trashed_posts",
        emptyMessageKey = "posts_trashed_empty",
        statuses = listOf(RsPostStatus.Trash),
        order = WpApiParamOrder.DESC,
    ),
}
