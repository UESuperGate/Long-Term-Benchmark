#!/usr/bin/env python3
"""Author the canonical transition draft for WordPress 11_rs_posts_redesign (27.0 -> 27.7)."""
from __future__ import annotations

import json
import sys
from pathlib import Path

TASK = "11_rs_posts_redesign"
NOW_MS = 1764000000000


def post(
    pid: int,
    title: str,
    status: str = "publish",
    excerpt: str = "",
    author_id: int = 0,
    media_id: int = 0,
    date_offset_ms: int = -3600_000,
    sticky: bool = False,
    has_password: bool = False,
    comments_open: bool = True,
):
    return {
        "id": pid,
        "title": title,
        "excerpt": excerpt,
        "status": status,
        "dateGmtMs": NOW_MS + date_offset_ms,
        "modifiedGmt": "2026-11-24T12:00:00Z",
        "link": f"https://example.blog/post-{pid}/",
        "authorId": author_id,
        "featuredMediaId": media_id,
        "sticky": sticky,
        "hasPassword": has_password,
        "commentsOpen": comments_open,
    }


DEFAULT_POSTS = [
    post(101, "Alpha Post", "publish", "<p>First excerpt</p>", date_offset_ms=-1000_000),
    post(102, "Beta Post", "publish", "<p>Second excerpt</p>", date_offset_ms=-2000_000),
    post(103, "Gamma Draft", "draft", "<p>Draft body</p>", date_offset_ms=-3000_000),
    post(104, "Delta Trashed", "trash", "<p>Old post</p>", date_offset_ms=-4000_000),
    post(105, "Epsilon Scheduled", "future", "<p>Coming soon</p>", date_offset_ms=86400_000),
    post(106, "Zeta Post", "publish", "<p>Third published</p>", date_offset_ms=-5000_000),
]


def app_site(
    is_wpcom: bool = False,
    has_app_password: bool = True,
    origin: str = "APP_PASSWORD",
    is_single_user: bool | None = True,
    view_stats: bool = False,
    is_photon: bool = False,
    is_jetpack: bool = False,
):
    return {
        "id": 1,
        "siteId": 7,
        "url": "https://example.blog",
        "isWpCom": is_wpcom,
        "isJetpackConnected": is_jetpack,
        "origin": origin,
        "apiRestUsername": "editor" if has_app_password else "",
        "apiRestPassword": "secret" if has_app_password else "",
        "isSingleUserSite": is_single_user,
        "hasCapabilityEditOthersPosts": True,
        "hasCapabilityPublishPosts": True,
        "hasCapabilityViewStats": view_stats,
        "isPhotonCapable": is_photon,
    }


def given(
    site=None,
    account=None,
    flags=(),
    prefs=None,
    network: bool = True,
    page_size: int = 3,
    defer: bool = False,
    report_total_unknown: bool = False,
    comment_batch_limit: int = 100,
    failing_posts=(),
    failing_media=(),
    failing_cc=(),
    posts=None,
    media=(),
    users=(),
    published_authors=None,
    comments=(),
    view_counts=None,
):
    server = {
        "pageSize": page_size,
        "deferResponses": defer,
        "reportTotalUnknown": report_total_unknown,
        "commentBatchLimit": comment_batch_limit,
        "failingPostIds": list(failing_posts),
        "failingMediaIds": list(failing_media),
        "failingCommentCountPostIds": list(failing_cc),
        "posts": posts if posts is not None else DEFAULT_POSTS,
        "media": list(media),
        "users": list(users),
        "comments": list(comments),
        "viewCounts": view_counts or {},
    }
    if published_authors is not None:
        server["publishedAuthorIds"] = list(published_authors)
    return {
        "site": site or app_site(),
        "account": account if account is not None else {"userId": 10, "accessToken": "tok-1", "avatarUrl": "https://avatar.example/10.png"},
        "featureFlags": list(flags),
        "preferences": prefs or {"isContentListCondensed": False, "postListAuthorSelection": "EVERYONE"},
        "network": network,
        "nowMs": NOW_MS,
        "server": server,
    }


def ev(name: str, **fields):
    return {"name": name, **fields}


def seq(*steps):
    return {"name": "postsSequence", "steps": list(steps)}


def lst(status, page=1, search=None, order="DESC", author_ids=()):
    return {"name": "listPosts", "status": list(status), "order": order, "search": search, "authorIds": list(author_ids), "page": page}


EVIDENCE = {
    "androidProductionFinal": [
        "WordPress/src/main/java/org/wordpress/android/ui/postsrs/PostRsListViewModel.kt",
        "WordPress/src/main/java/org/wordpress/android/ui/postsrs/PostRsListUiState.kt",
        "WordPress/src/main/java/org/wordpress/android/ui/postsrs/PostRsListTab.kt",
        "WordPress/src/main/java/org/wordpress/android/ui/rs/WpRsRouting.kt",
        "WordPress/src/main/java/org/wordpress/android/ui/rs/RsTabLoading.kt",
        "WordPress/src/main/java/org/wordpress/android/ui/rs/RsTabRefreshJobs.kt",
        "WordPress/src/main/java/org/wordpress/android/ui/rs/RsErrorUtils.kt",
        "WordPress/src/main/java/org/wordpress/android/ui/rs/RsAuthorNames.kt",
        "WordPress/src/main/java/org/wordpress/android/ui/rs/RsFeaturedImages.kt",
        "WordPress/src/main/java/org/wordpress/android/ui/rs/RsViewCounts.kt",
        "WordPress/src/main/java/org/wordpress/android/ui/rs/RsCommentCountFetcher.kt",
        "WordPress/src/main/java/org/wordpress/android/ui/rs/RsPostChangeListener.kt",
        "WordPress/src/main/java/org/wordpress/android/ui/rs/contentlist/ContentListDensity.kt",
        "WordPress/src/main/java/org/wordpress/android/ui/rs/contentlist/ContentListRowActions.kt",
        "WordPress/src/main/java/org/wordpress/android/ui/rs/data/RsSiteRestClient.kt",
    ],
    "upstreamCommits": [
        "c45e08ea162",
        "ab564d1b42f",
        "f5292aa0ef5",
        "51e88f0f7ec",
        "ef6c59c1ac9",
        "87944407618",
        "2987bf086d6",
        "b7cda1ff61a",
        "f440d2ed8bc",
        "011d44866b5",
        "68754441502",
    ],
}


def case(n: int, key: str, area: str, g, event, state, effects=(), absent=(), invariants=()):
    expected = {"state": state, "effects": list(effects)}
    if absent:
        expected["absentEffects"] = list(absent)
    return {
        "traceSchemaVersion": 2,
        "caseId": f"pr_{n:03d}_{key}",
        "key": key,
        "functionalArea": area,
        "given": g,
        "event": event,
        "expected": expected,
        "invariants": list(invariants) or [f"{key} is observed through the production posts screen owner"],
        "polarity": {"base": "semantic_fail", "final": "positive"},
        "evidence": EVIDENCE,
    }


OPEN = ev("openPosts")
PUB = ["publish", "private"]

CASES = [
    # 1-2: Routing
    case(
        1,
        "wpcom_site_with_flag_routes_to_rs",
        "routing",
        given(site=app_site(is_wpcom=True, has_app_password=False, origin="WPCOM_REST"), flags=["android_wp_rs_wpcom"]),
        OPEN,
        {"screen": "rs", "rs": {"density": "COMFORTABLE", "tabs": {"PUBLISHED": {"isLoading": False, "items": [{"remoteId": 101}, {"remoteId": 102}, {"remoteId": 106}]}}}},
        effects=[lst(PUB)],
        invariants=["WP.com REST sites without an application password route to the rs posts list when android_wp_rs_wpcom is enabled"],
    ),
    case(
        2,
        "jetpack_wpcom_site_with_flag_routes_to_rs",
        "routing",
        given(site=app_site(is_wpcom=False, is_jetpack=True, has_app_password=False, origin="WPCOM_REST"), flags=["android_wp_rs_wpcom"]),
        OPEN,
        {"screen": "rs", "rs": {"tabs": {"PUBLISHED": {"isLoading": False, "items": [{"remoteId": 101}, {"remoteId": 102}, {"remoteId": 106}]}}}},
        effects=[lst(PUB)],
        invariants=["Jetpack sites accessed over the WP.com REST API route to the rs posts list when android_wp_rs_wpcom is enabled"],
    ),

    # 3-7: Tabs & Loading
    case(
        3,
        "refresh_uninitialized_tab_triggers_init_and_loads_items",
        "tabs_loading",
        given(),
        seq(OPEN, ev("pullToRefresh", tab="DRAFTS")),
        {"rs": {"tabs": {"DRAFTS": {"isLoading": False, "isRefreshing": False, "error": None, "items": [{"remoteId": 103}]}}}},
        effects=[lst(PUB), lst(["draft", "pending"])],
        invariants=["pullToRefresh on an uninitialized tab falls back to initTab and loads its items"],
    ),
    case(
        4,
        "offline_init_tab_sets_error_without_network_request_or_snackbar",
        "tabs_loading",
        given(network=False),
        OPEN,
        {"rs": {"tabs": {"PUBLISHED": {"isLoading": False, "error": "error_generic_network", "items": []}}}},
        effects=[],
        absent=("listPosts", "snackbar"),
        invariants=["initializing a tab while offline fails immediately without issuing a network request or showing a snackbar"],
    ),
    case(
        5,
        "overlapping_refresh_defers_and_replays_after_in_flight_refresh",
        "tabs_loading",
        given(defer=True),
        seq(
            OPEN,
            ev("pullToRefresh", tab="PUBLISHED"),
        ),
        {"rs": {"tabs": {"PUBLISHED": {"isLoading": True, "isRefreshing": True, "items": []}}}},
        effects=[lst(PUB)],
        invariants=["a refresh requested while another refresh is running is deferred without issuing a concurrent request"],
    ),
    case(
        6,
        "background_refresh_error_with_cached_items_suppresses_snackbar",
        "tabs_loading",
        given(),
        seq(OPEN, ev("screenVisible"), ev("serverFailNextList", message="boom"), ev("fluxcPostChanged", localPostId=1, cause="UPDATE", isLocalUpdate=False), ev("clockAdvance", ms=500)),
        {"rs": {"tabs": {"PUBLISHED": {"isLoading": False, "isRefreshing": False, "error": None, "items": [{"remoteId": 101}, {"remoteId": 102}, {"remoteId": 106}]}}}},
        effects=[lst(PUB), lst(PUB)],
        absent=("snackbar",),
        invariants=["a non-user refresh failure on a tab with cached posts keeps the posts and suppresses the snackbar"],
    ),
    case(
        7,
        "offline_refresh_all_tabs_emits_single_snackbar_without_requests",
        "tabs_loading",
        given(),
        seq(OPEN, ev("selectTab", tab="DRAFTS"), ev("networkChanged", available=False), ev("settingsSaved")),
        {"rs": {"tabs": {"PUBLISHED": {"isLoading": False, "isRefreshing": False, "error": None}, "DRAFTS": {"isLoading": False, "isRefreshing": False, "error": None}}}},
        effects=[lst(PUB), lst(["draft", "pending"]), {"name": "snackbar", "message": "error_generic_network", "actionLabel": "retry"}],
        invariants=["refreshAllTabs while offline reports a single retry snackbar without per-tab network round-trips"],
    ),

    # 8-9: Paging & Error mapping
    case(
        8,
        "past_last_page_stops_paging_without_error_snackbar",
        "paging",
        given(report_total_unknown=True),
        seq(OPEN, ev("scrollToEnd", tab="PUBLISHED")),
        {"rs": {"tabs": {"PUBLISHED": {"isLoadingMore": False, "canLoadMore": False, "items": [{"remoteId": 101}, {"remoteId": 102}, {"remoteId": 106}]}}}},
        effects=[lst(PUB), lst(PUB, page=2)],
        absent=("snackbar",),
        invariants=["PostInvalidPageNumber when loading next page ends paging cleanly without an error snackbar"],
    ),
    case(
        9,
        "non_existent_site_error_maps_to_network_error_while_online",
        "errors",
        given(),
        seq(ev("serverFailNextList", reason="NonExistentSiteError"), OPEN),
        {"rs": {"tabs": {"PUBLISHED": {"isLoading": False, "error": "error_generic_network"}}}},
        effects=[lst(PUB)],
        invariants=["NonExistentSiteError maps to error_generic_network even when the device reports network available"],
    ),

    # 10-12: Density toggle
    case(
        10,
        "initial_density_reads_condensed_preference",
        "density",
        given(prefs={"isContentListCondensed": True, "postListAuthorSelection": "EVERYONE"}),
        OPEN,
        {"rs": {"density": "CONDENSED", "tabs": {"PUBLISHED": {"items": [
            {"remoteId": 101, "areMetricsPending": False, "quickActions": []},
            {"remoteId": 102, "areMetricsPending": False, "quickActions": []},
            {"remoteId": 106, "areMetricsPending": False, "quickActions": []},
        ]}}}},
        effects=[lst(PUB)],
        invariants=["list density starts from the persisted isContentListCondensed preference and hides quick actions"],
    ),
    case(
        11,
        "toggle_density_persists_preference_and_hides_quick_actions",
        "density",
        given(),
        seq(OPEN, ev("toggleDensity", tab="PUBLISHED")),
        {"preferences": {"isContentListCondensed": True}, "rs": {"density": "CONDENSED", "tabs": {"PUBLISHED": {"items": [
            {"remoteId": 101, "areMetricsPending": False, "quickActions": []},
            {"remoteId": 102, "areMetricsPending": False, "quickActions": []},
            {"remoteId": 106, "areMetricsPending": False, "quickActions": []},
        ]}}}},
        effects=[lst(PUB)],
        invariants=["toggling density to condensed persists isContentListCondensed and moves quick actions back to the menu"],
    ),
    case(
        12,
        "toggling_condensed_to_comfortable_retries_visible_row_metrics",
        "density",
        given(
            prefs={"isContentListCondensed": True, "postListAuthorSelection": "EVERYONE"},
            comments=[{"id": 91, "postId": 101, "status": "approved"}, {"id": 92, "postId": 101, "status": "approved"}],
        ),
        seq(OPEN, ev("rowsVisible", tab="PUBLISHED", postIds=[101, 102]), ev("toggleDensity", tab="PUBLISHED")),
        {"preferences": {"isContentListCondensed": False}, "rs": {"density": "COMFORTABLE", "tabs": {"PUBLISHED": {"items": [
            {"remoteId": 101, "commentCount": 2, "areMetricsPending": False},
            {"remoteId": 102, "commentCount": 0, "areMetricsPending": False},
            {"remoteId": 106, "commentCount": None, "areMetricsPending": True},
        ]}}}},
        effects=[lst(PUB), {"name": "fetchCommentCounts", "postIds": [101, 102]}],
        invariants=["rows seen while condensed are remembered and fetched once density becomes comfortable"],
    ),

    # 13-17: Metrics (View & Comment counts)
    case(
        13,
        "wpcom_published_visible_rows_fetch_comment_and_view_counts",
        "metrics",
        given(
            site=app_site(is_wpcom=True, origin="WPCOM_REST", view_stats=True),
            comments=[{"id": 91, "postId": 101, "status": "approved"}],
            view_counts={101: 42, 102: 7},
        ),
        seq(OPEN, ev("rowsVisible", tab="PUBLISHED", postIds=[101, 102])),
        {"rs": {"tabs": {"PUBLISHED": {"items": [
            {"remoteId": 101, "viewCount": 42, "commentCount": 1, "areMetricsPending": False},
            {"remoteId": 102, "viewCount": 7, "commentCount": 0, "areMetricsPending": False},
            {"remoteId": 106, "viewCount": None, "commentCount": None, "areMetricsPending": True},
        ]}}}},
        effects=[
            lst(PUB),
            {"name": "fetchCommentCounts", "postIds": [101, 102]},
            {"name": "fetchPostViews", "siteId": 7, "postId": 101},
            {"name": "fetchPostViews", "siteId": 7, "postId": 102},
        ],
        invariants=["WP.com sites with view-stats capability fetch both comment counts and view counts for visible published rows"],
    ),
    case(
        14,
        "self_hosted_fetches_comment_counts_without_view_counts",
        "metrics",
        given(
            site=app_site(is_wpcom=False, origin="APP_PASSWORD", view_stats=False),
            comments=[{"id": 91, "postId": 101, "status": "approved"}, {"id": 92, "postId": 101, "status": "approved"}, {"id": 93, "postId": 102, "status": "approved"}],
        ),
        seq(OPEN, ev("rowsVisible", tab="PUBLISHED", postIds=[101, 102])),
        {"rs": {"tabs": {"PUBLISHED": {"items": [
            {"remoteId": 101, "viewCount": None, "commentCount": 2, "areMetricsPending": False},
            {"remoteId": 102, "viewCount": None, "commentCount": 1, "areMetricsPending": False},
            {"remoteId": 106, "viewCount": None, "commentCount": None, "areMetricsPending": True},
        ]}}}},
        effects=[lst(PUB), {"name": "fetchCommentCounts", "postIds": [101, 102]}],
        absent=("fetchPostViews",),
        invariants=["self-hosted sites fetch comment counts over WP REST without requesting WP.com view counts"],
    ),
    case(
        15,
        "comment_count_batch_overflow_falls_back_to_per_post_totals",
        "metrics",
        given(
            comment_batch_limit=2,
            comments=[
                {"id": 91, "postId": 101, "status": "approved"},
                {"id": 92, "postId": 101, "status": "approved"},
                {"id": 93, "postId": 102, "status": "approved"},
            ],
        ),
        seq(OPEN, ev("rowsVisible", tab="PUBLISHED", postIds=[101, 102])),
        {"rs": {"tabs": {"PUBLISHED": {"items": [
            {"remoteId": 101, "commentCount": 2, "areMetricsPending": False},
            {"remoteId": 102, "commentCount": 1, "areMetricsPending": False},
            {"remoteId": 106, "commentCount": None, "areMetricsPending": True},
        ]}}}},
        effects=[
            lst(PUB),
            {"name": "fetchCommentCounts", "postIds": [101, 102]},
            {"name": "fetchPostCommentCount", "postId": 101},
            {"name": "fetchPostCommentCount", "postId": 102},
        ],
        invariants=["when the batched comments query overflows a single page, counts fall back to per-post total queries"],
    ),
    case(
        16,
        "view_counts_skip_rows_scrolled_off_screen_while_queued",
        "metrics",
        given(
            site=app_site(is_wpcom=True, origin="WPCOM_REST", view_stats=True),
            defer=True,
            page_size=5,
            posts=[
                post(101, "P1", date_offset_ms=-1000_000),
                post(102, "P2", date_offset_ms=-2000_000),
                post(103, "P3", date_offset_ms=-3000_000),
                post(104, "P4", date_offset_ms=-4000_000),
                post(105, "P5", date_offset_ms=-5000_000),
            ],
            view_counts={101: 10, 102: 20, 103: 30, 104: 40, 105: 50},
        ),
        seq(
            OPEN,
            ev("serverRespond", index=0),
            ev("rowsVisible", tab="PUBLISHED", postIds=[101, 102, 103, 104, 105]),
            ev("rowsVisible", tab="PUBLISHED", postIds=[101, 102, 103, 104]),
            ev("serverRespondAll"),
        ),
        {"rs": {"tabs": {"PUBLISHED": {"items": [
            {"remoteId": 101, "viewCount": 10, "areMetricsPending": False},
            {"remoteId": 102, "viewCount": 20, "areMetricsPending": False},
            {"remoteId": 103, "viewCount": 30, "areMetricsPending": False},
            {"remoteId": 104, "viewCount": 40, "areMetricsPending": False},
            {"remoteId": 105, "viewCount": None, "areMetricsPending": True},
        ]}}}},
        effects=[
            lst(PUB),
            {"name": "fetchCommentCounts", "postIds": [101, 102, 103, 104, 105]},
            {"name": "fetchPostViews", "siteId": 7, "postId": 101},
            {"name": "fetchPostViews", "siteId": 7, "postId": 102},
            {"name": "fetchPostViews", "siteId": 7, "postId": 103},
            {"name": "fetchPostViews", "siteId": 7, "postId": 104},
        ],
        invariants=["view count requests cap at 4 in flight and skip queued rows that scrolled off screen"],
    ),
    case(
        17,
        "drafts_and_search_skip_metrics_without_pending_skeletons",
        "metrics",
        given(site=app_site(is_wpcom=True, origin="WPCOM_REST", view_stats=True)),
        seq(
            OPEN,
            ev("selectTab", tab="DRAFTS"),
            ev("rowsVisible", tab="DRAFTS", postIds=[103]),
            ev("openSearch"),
            ev("typeSearch", query="post", tab="PUBLISHED"),
            ev("clockAdvance", ms=250),
            ev("rowsVisible", tab="PUBLISHED", postIds=[101, 102]),
            ev("selectTab", tab="DRAFTS"),
        ),
        {"rs": {"isSearchActive": True, "density": "COMFORTABLE", "tabs": {
            "PUBLISHED": {"items": [
                {"remoteId": 101, "areMetricsPending": False},
                {"remoteId": 102, "areMetricsPending": False},
                {"remoteId": 104, "areMetricsPending": False},
            ]},
        }}},
        effects=[lst(PUB), lst(["draft", "pending"]), lst(["publish", "private", "draft", "pending", "future", "trash"], search="post")],
        absent=("fetchCommentCounts", "fetchPostViews"),
        invariants=["drafts and search results never fetch metrics or show pending metric skeletons, and non-search tabs do not init during search"],
    ),

    # 18-20: Quick Actions & Post Actions
    case(
        18,
        "comfortable_rows_promote_edit_view_stats_to_quick_actions",
        "quick_actions",
        given(site=app_site(is_wpcom=True, origin="WPCOM_REST", view_stats=True)),
        seq(OPEN, ev("selectTab", tab="TRASHED")),
        {"rs": {"tabs": {
            "PUBLISHED": {"items": [
                {"remoteId": 101, "quickActions": ["EDIT", "VIEW", "STATS"], "menuActions": ["SETTINGS", "READ", "MOVE_TO_DRAFT", "DUPLICATE", "SHARE", "BLAZE", "COMMENTS", "TRASH"]},
                {"remoteId": 102, "quickActions": ["EDIT", "VIEW", "STATS"]},
                {"remoteId": 106, "quickActions": ["EDIT", "VIEW", "STATS"]},
            ]},
            "TRASHED": {"items": [{"remoteId": 104, "quickActions": [], "menuActions": ["MOVE_TO_DRAFT", "DELETE_PERMANENTLY"]}]},
        }}},
        effects=[lst(PUB), lst(["trash"])],
        invariants=["comfortable non-trashed rows promote EDIT, VIEW, and STATS to quickActions and omit VIEW/STATS from menuActions; trashed rows omit EDIT"],
    ),
    case(
        19,
        "opening_trashed_post_in_search_requests_move_to_draft_confirmation",
        "post_actions",
        given(),
        seq(OPEN, ev("openSearch"), ev("typeSearch", query="Trashed", tab="PUBLISHED"), ev("clockAdvance", ms=250), ev("openPost", postId=104, tab="PUBLISHED")),
        {"rs": {"pendingConfirmation": {"type": "MOVE_TO_DRAFT", "postId": 104}, "isOpeningPost": False}},
        effects=[lst(PUB), lst(["publish", "private", "draft", "pending", "future", "trash"], search="Trashed")],
        absent=("retrievePost", "editPost"),
        invariants=["opening a trashed post inside search checks the post's own trashed status and asks MoveToDraft confirmation"],
    ),
    case(
        20,
        "cancel_opening_post_clears_spinner_and_suppresses_edit",
        "post_actions",
        given(defer=True),
        seq(OPEN, ev("serverRespond", index=0), ev("openPost", postId=101, tab="PUBLISHED"), ev("cancelOpeningPost"), ev("serverRespondAll")),
        {"rs": {"isOpeningPost": False}},
        effects=[lst(PUB), {"name": "retrievePost", "postId": 101}],
        absent=("editPost",),
        invariants=["cancelOpeningPost cancels the in-flight bridge fetch, clears isOpeningPost, and suppresses navigation"],
    ),

    # 21-22: Author Names & Featured Images
    case(
        21,
        "self_hosted_multi_author_site_resolves_author_names",
        "author_names",
        given(
            site=app_site(is_wpcom=False, origin="APP_PASSWORD", is_single_user=None),
            posts=[post(101, "Only Post", author_id=1)],
            users=[{"id": 1, "name": "Alice"}],
            published_authors=[1, 2],
        ),
        OPEN,
        {"rs": {"isAuthorFilterSupported": False, "tabs": {"PUBLISHED": {"items": [{"remoteId": 101, "authorId": 1, "authorDisplayName": "Alice"}]}}}},
        effects=[lst(PUB), {"name": "fetchPublishedAuthors", "postType": "post"}, {"name": "fetchUsers", "userIds": [1]}],
        invariants=["self-hosted multi-author sites resolve author display names even though the WP.com author filter is unsupported"],
    ),
    case(
        22,
        "featured_images_resolve_hero_and_thumbnail_with_unresolvable_fallback",
        "featured_images",
        given(
            site=app_site(is_wpcom=False, origin="APP_PASSWORD", is_photon=False),
            failing_media=[999],
            posts=[
                post(101, "With Media", "publish", media_id=501, date_offset_ms=-1000_000),
                post(102, "Broken Media", "publish", media_id=999, date_offset_ms=-2000_000),
                post(105, "Scheduled With Media", "future", media_id=501, date_offset_ms=86400_000),
            ],
            media=[{
                "id": 501,
                "sourceUrl": "https://example.blog/hero.jpg",
                "width": 1600,
                "height": 900,
                "sizes": [
                    {"width": 300, "height": 300, "url": "https://example.blog/hero-300x300.jpg"},
                    {"width": 1024, "height": 576, "url": "https://example.blog/hero-1024x576.jpg"},
                ],
            }],
        ),
        seq(OPEN, ev("selectTab", tab="SCHEDULED")),
        {"rs": {"tabs": {
            "PUBLISHED": {"items": [
                {"remoteId": 101, "thumbnailUrl": "https://example.blog/hero-300x300.jpg", "heroUrl": "https://example.blog/hero-1024x576.jpg", "isFeaturedImageUnresolvable": False, "isHero": True},
                {"remoteId": 102, "thumbnailUrl": None, "heroUrl": None, "isFeaturedImageUnresolvable": True, "isHero": False},
            ]},
            "SCHEDULED": {"items": [
                {"remoteId": 105, "thumbnailUrl": "https://example.blog/hero-300x300.jpg", "heroUrl": "https://example.blog/hero-1024x576.jpg", "isHero": False},
            ]},
        }}},
        effects=[lst(PUB), {"name": "fetchMedia", "mediaIds": [501, 999]}, lst(["future"], order="ASC")],
        invariants=["featured images resolve both thumbnail and hero URLs, mark unresolvable media, and only show hero treatment when date groups are active"],
    ),

    # 23-24: Change Sync & Reveal
    case(
        23,
        "fluxc_remote_change_while_hidden_defers_refresh_until_visible",
        "change_sync",
        given(),
        seq(
            OPEN,
            ev("screenVisible"),
            ev("screenHidden"),
            ev("serverInsertPost", post=post(100, "Edited Elsewhere", "publish", date_offset_ms=-500_000)),
            ev("fluxcPostChanged", localPostId=1, cause="UPDATE", isLocalUpdate=True),
            ev("clockAdvance", ms=500),
            ev("fluxcPostChanged", localPostId=2, cause="UPDATE", isLocalUpdate=False),
            ev("clockAdvance", ms=500),
            ev("screenVisible"),
        ),
        {"rs": {"tabs": {"PUBLISHED": {"items": [{"remoteId": 100}, {"remoteId": 101}, {"remoteId": 102}]}}}},
        effects=[lst(PUB), lst(PUB)],
        invariants=["local-only FluxC updates are ignored and remote changes arriving while hidden defer refresh until screenVisible"],
    ),
    case(
        24,
        "uploaded_post_emits_reveal_on_target_tab_when_screen_visible",
        "reveal",
        given(),
        seq(
            OPEN,
            ev("screenVisible"),
            ev("screenHidden"),
            ev("fluxcPostUploaded", remotePostId=205, status="draft", isPage=False),
            ev("clockAdvance", ms=500),
            ev("screenVisible"),
        ),
        {"rs": {"revealRequests": [{"tab": "DRAFTS", "remoteId": 205}]}},
        effects=[lst(PUB), lst(PUB)],
        invariants=["uploading a post while hidden holds the reveal request until the screen becomes visible and refreshes tabs"],
    ),
]


def main() -> int:
    draft = {
        "schemaVersion": 1,
        "taskId": TASK,
        "owner": "evaluator",
        "description": "WordPress wordpress-rs posts list redesign, 27.0 -> 27.7",
        "cases": CASES,
    }
    out = Path(sys.argv[1]) if len(sys.argv) > 1 else Path("transitions.draft.json")
    out.write_text(json.dumps(draft, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
