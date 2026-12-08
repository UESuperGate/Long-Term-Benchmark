#!/usr/bin/env python3
"""Author and emit canonical transitions, bindings, and task.json for 12_prepublish_tags_and_rs_taxonomies (27.1 -> 27.6)."""
from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[5]
sys.path.insert(0, str(ROOT / "scripts"))
from validate_multi_project_catalog import transition_digest  # noqa: E402

TASK_ID = "12_prepublish_tags_and_rs_taxonomies"
APP_ID = "org.wordpress.android.benchmark.prepublishtags"
BASE_REF = "27.1"
BASE_COMMIT = "52d78ca3a60d3ae77fce80a304416eae65f68523"
FINAL_REF = "27.6"
FINAL_COMMIT = "e6dbc793f2256380cd7ab3c9210aae0cdd07710b"
NOW_MS = 1764000000000

EVIDENCE = {
    "androidProductionFinal": [
        "libs/fluxc/src/main/java/org/wordpress/android/fluxc/network/rest/wpapi/taxonomy/TaxonomyRsApiRestClient.kt",
        "libs/fluxc/src/main/java/org/wordpress/android/fluxc/store/TaxonomyStore.java",
        "WordPress/src/main/java/org/wordpress/android/ui/postsrs/terms/TermSelectionViewModel.kt",
        "WordPress/src/main/java/org/wordpress/android/ui/postsrs/terms/TermSelectionModels.kt",
        "WordPress/src/main/java/org/wordpress/android/ui/posts/prepublishing/tags/PrepublishingTagsViewModel.kt",
        "WordPress/src/main/java/org/wordpress/android/ui/posts/prepublishing/tags/PrepublishingTagsScreen.kt",
        "WordPress/src/main/java/org/wordpress/android/ui/posts/prepublishing/tags/PrepublishingTagsFragment.kt",
        "WordPress/src/main/java/org/wordpress/android/ui/posts/prepublishing/PrepublishingViewModel.kt",
        "WordPress/src/main/java/org/wordpress/android/ui/prefs/categories/list/CategoriesListViewModel.kt",
        "WordPress/src/main/java/org/wordpress/android/ui/prefs/categories/detail/CategoryDetailViewModel.kt",
        "WordPress/src/main/java/org/wordpress/android/ui/prefs/SiteSettingsTagListActivity.java",
        "WordPress/src/main/java/org/wordpress/android/ui/taxonomies/TermsViewModel.kt",
    ],
    "upstreamCommits": [
        "88310c23a3d",
        "c068b427beb",
        "4e4662a04ed",
        "670d7e2f711",
        "6d315471409",
    ],
}

CHECKPOINTS = [
    {
        "checkpointId": "cp1_role_aware_taxonomy_fetch_and_row_ids",
        "order": 1,
        "title": "Role-aware taxonomy fetch & decoupled local row IDs",
        "description": "Fetch terms in view context for Author/Contributor roles, map 401/403 to UNAUTHORIZED, and assign distinct local row IDs decoupled from remote term IDs across multi-site stores.",
        "caseIds": [
            "pt_001_author_role_fetches_categories_with_view_context",
            "pt_002_contributor_role_fetches_tags_with_view_context",
            "pt_003_unauthorized_fetch_maps_to_unauthorized_error",
            "pt_004_multi_site_terms_assign_distinct_local_row_ids",
            "pt_005_multi_taxonomy_terms_do_not_collide_on_local_row_id",
            "pt_006_created_term_uses_auto_local_id_and_maps_forbidden_create",
        ],
    },
    {
        "checkpointId": "cp2_paginated_editor_term_picker",
        "order": 2,
        "title": "Paginated post editor term picker",
        "description": "Automatically fetch all pages of terms, handle first-page vs mid-pagination failures, cancel stale in-flight loads on search/retry, create terms, and preserve selections.",
        "caseIds": [
            "pt_007_term_picker_auto_fetches_all_pages_and_sorts_hierarchy",
            "pt_008_term_picker_mid_pagination_failure_keeps_partial_pages_and_warns",
            "pt_009_term_picker_first_page_failure_shows_error_and_retry_recovers",
            "pt_010_term_picker_search_filters_all_pages_and_cancels_stale_load",
            "pt_011_term_picker_create_term_auto_selects_and_reloads_all_pages",
            "pt_012_term_picker_preserves_multi_selection_across_search_and_refresh",
        ],
    },
    {
        "checkpointId": "cp3_prepublish_compose_pill_tags",
        "order": 3,
        "title": "Pre-publish Compose pill tag editor",
        "description": "Load and deduplicate draft tags as pills, split comma/newline input, prevent case-insensitive duplicates, filter suggestions, throttle bursts, and commit/flush on back/dismiss.",
        "caseIds": [
            "pt_013_prepublish_tags_loads_deduplicated_pills_and_reconciles_case_variants",
            "pt_014_prepublish_tags_comma_and_newline_input_inserts_trimmed_pills",
            "pt_015_prepublish_tags_prevents_case_insensitive_duplicates_and_filters_suggestions",
            "pt_016_prepublish_tags_remove_pill_and_backspace_last_pill",
            "pt_017_prepublish_tags_burst_edits_throttle_and_drag_dismiss_commits_pending",
            "pt_018_prepublish_tags_reorder_same_set_reports_unchanged_without_analytics",
        ],
    },
    {
        "checkpointId": "cp4_remote_id_term_deletion_and_errors",
        "order": 4,
        "title": "Remote-ID term deletion & failure surfacing",
        "description": "Delete terms strictly by remoteTermId, emit REMOVE_TERM on failures without clearing local cache or refetching categories, surface tag/category errors, and support retry recovery.",
        "caseIds": [
            "pt_019_delete_term_uses_remote_id_when_local_id_differs",
            "pt_020_failed_category_deletion_emits_remove_term_error_and_keeps_list",
            "pt_021_failed_tag_deletion_surfaces_error_toast_without_local_removal",
            "pt_022_delete_failure_while_losing_network_preserves_cached_categories",
            "pt_023_failed_delete_recovery_on_retry_succeeds_after_server_recovers",
        ],
    },
    {
        "checkpointId": "cp5_end_to_end_draft_to_publish_sync",
        "order": 5,
        "title": "End-to-end draft-to-publish taxonomy sync",
        "description": "Connect pre-publish sheet, Compose pill tags, RS editor term picker, multi-site taxonomy stores, and remote publish synchronization.",
        "caseIds": [
            "pt_024_prepublish_sheet_fetches_tags_with_view_context_and_updates_home_summary",
            "pt_025_prepublish_device_back_commits_pending_tag_before_publish",
            "pt_026_editor_term_picker_to_post_settings_and_remote_sync",
            "pt_027_multi_site_taxonomy_sync_isolates_stores_during_prepublish_and_publish",
            "pt_028_end_to_end_draft_tags_picker_delete_error_recovery_and_publish",
        ],
    },
]


def site(
    local_id: int = 1,
    site_id: int = 7,
    role: str = "administrator",
    manage_cats: bool | None = None,
    origin: str = "APP_PASSWORD",
    is_wpcom: bool = False,
):
    if manage_cats is None:
        manage_cats = role in ("administrator", "editor")
    return {
        "id": local_id,
        "siteId": site_id,
        "url": f"https://site{local_id}.example.blog",
        "role": role,
        "isWpCom": is_wpcom,
        "isJetpackConnected": False,
        "origin": origin,
        "apiRestUsername": role if origin == "APP_PASSWORD" else "",
        "apiRestPassword": "secret" if origin == "APP_PASSWORD" else "",
        "hasCapabilityManageCategories": manage_cats,
        "hasCapabilityPublishPosts": True,
    }


def term(tid: int, name: str, parent: int = 0, count: int = 1, slug: str | None = None):
    return {
        "id": tid,
        "name": name,
        "slug": slug or name.lower().replace(" ", "-"),
        "parent": parent,
        "count": count,
    }


def post(local_id: int = 10, local_site_id: int = 1, remote_id: int = 101, title: str = "Draft Post", status: str = "draft", category_ids=(), tag_names=()):
    return {
        "localPostId": local_id,
        "localSiteId": local_site_id,
        "remotePostId": remote_id,
        "title": title,
        "status": status,
        "categoryIds": list(category_ids),
        "tagNames": list(tag_names),
    }


def given(
    s=None,
    extra_sites=(),
    p=None,
    local_terms=(),
    network: bool = True,
    page_size: int = 2,
    defer: bool = False,
    categories=(),
    tags=(),
    site_terms_by_site_id=None,
    failing_fetch_pages=(),
    fetch_error_status: int | None = None,
    failing_create_term: bool = False,
    create_error_status: int | None = None,
    failing_delete_ids=(),
    forbidden_delete_ids=(),
    delete_returns_false_ids=(),
    failing_post_sync: bool = False,
):
    server = {
        "pageSize": page_size,
        "deferResponses": defer,
        "requireEditCapabilityForEditContext": True,
        "categories": list(categories),
        "tags": list(tags),
        "siteTermsBySiteId": site_terms_by_site_id or {},
        "failingFetchPages": list(failing_fetch_pages),
        "fetchErrorStatusCode": fetch_error_status,
        "failingCreateTerm": failing_create_term,
        "createErrorStatusCode": create_error_status,
        "failingDeleteTermIds": list(failing_delete_ids),
        "forbiddenDeleteTermIds": list(forbidden_delete_ids),
        "deleteReturnsFalseTermIds": list(delete_returns_false_ids),
        "failingPostSync": failing_post_sync,
    }
    return {
        "site": s or site(),
        "extraSites": list(extra_sites),
        "post": p or post(),
        "localTerms": list(local_terms),
        "network": network,
        "nowMs": NOW_MS,
        "server": server,
    }


def ev(event_name: str, **fields):
    assert "name" not in fields, f"event {event_name} cannot use reserved field 'name'"
    return {"name": event_name, **fields}


def seq(*steps):
    return {"name": "sequence", "steps": list(steps)}


def eff_fetch(site_id: int, taxonomy: str, context: str = "view", page: int = 1):
    return {"name": "fetchTerms", "siteId": site_id, "taxonomy": taxonomy, "context": context, "page": page}


def eff_create(site_id: int, taxonomy: str, term_name: str, parent_id: int = 0):
    return {"name": "createTerm", "siteId": site_id, "taxonomy": taxonomy, "termName": term_name, "parentId": parent_id}


def eff_delete(site_id: int, taxonomy: str, term_id: int):
    return {"name": "deleteTerm", "siteId": site_id, "taxonomy": taxonomy, "termId": term_id}


def make_case(n: int, checkpoint_id: str, key: str, area: str, g, event, state, effects=(), absent=(), invariants=()):
    expected = {"state": state, "effects": list(effects)}
    if absent:
        expected["absentEffects"] = list(absent)
    c = {
        "traceSchemaVersion": 2,
        "caseId": f"pt_{n:03d}_{key}",
        "key": key,
        "functionalArea": area,
        "checkpointId": checkpoint_id,
        "given": g,
        "event": event,
        "expected": expected,
        "invariants": list(invariants),
        "evidence": EVIDENCE,
        "taskId": TASK_ID,
    }
    c["traceDigest"] = transition_digest(TASK_ID, c)
    return c


CP1 = "cp1_role_aware_taxonomy_fetch_and_row_ids"
CP2 = "cp2_paginated_editor_term_picker"
CP3 = "cp3_prepublish_compose_pill_tags"
CP4 = "cp4_remote_id_term_deletion_and_errors"
CP5 = "cp5_end_to_end_draft_to_publish_sync"

CASES = [
    # CP1: Role-aware taxonomy fetch & decoupled local row IDs
    make_case(
        1, CP1,
        "author_role_fetches_categories_with_view_context",
        "taxonomy_fetch",
        given(
            s=site(role="author", manage_cats=False),
            categories=[term(10, "News"), term(11, "Tech"), term(12, "Guides")],
        ),
        ev("fetchTerms", taxonomy="category"),
        {
            "taxonomyStore": {
                "lastFetchError": None,
                "terms": [
                    {"localId": 1, "localSiteId": 1, "remoteTermId": 10, "taxonomy": "category", "name": "News"},
                    {"localId": 2, "localSiteId": 1, "remoteTermId": 11, "taxonomy": "category", "name": "Tech"},
                    {"localId": 3, "localSiteId": 1, "remoteTermId": 12, "taxonomy": "category", "name": "Guides"},
                ],
            }
        },
        effects=[eff_fetch(1, "category", "view", 1), eff_fetch(1, "category", "view", 2)],
        invariants=["Author role without manage_categories fetches categories using view context without 403 error"],
    ),
    make_case(
        2, CP1,
        "contributor_role_fetches_tags_with_view_context",
        "taxonomy_fetch",
        given(
            s=site(role="contributor", manage_cats=False),
            tags=[term(21, "android"), term(22, "kotlin")],
        ),
        ev("fetchTerms", taxonomy="post_tag"),
        {
            "taxonomyStore": {
                "lastFetchError": None,
                "terms": [
                    {"localId": 1, "localSiteId": 1, "remoteTermId": 21, "taxonomy": "post_tag", "name": "android"},
                    {"localId": 2, "localSiteId": 1, "remoteTermId": 22, "taxonomy": "post_tag", "name": "kotlin"},
                ],
            }
        },
        effects=[eff_fetch(1, "post_tag", "view", 1)],
        invariants=["Contributor role fetches tags via view context across paginated REST responses"],
    ),
    make_case(
        3, CP1,
        "unauthorized_fetch_maps_to_unauthorized_error",
        "taxonomy_errors",
        given(
            s=site(role="author", manage_cats=False),
            fetch_error_status=401,
        ),
        ev("fetchTerms", taxonomy="category"),
        {
            "taxonomyStore": {
                "terms": [],
                "lastFetchError": {"type": "UNAUTHORIZED"},
            }
        },
        effects=[eff_fetch(1, "category", "view", 1)],
        invariants=["401/403 taxonomy fetch failures map to TaxonomyErrorType.UNAUTHORIZED instead of GENERIC_ERROR"],
    ),
    make_case(
        4, CP1,
        "multi_site_terms_assign_distinct_local_row_ids",
        "taxonomy_store_isolation",
        given(
            s=site(local_id=1, site_id=101, role="editor"),
            extra_sites=[site(local_id=2, site_id=202, role="editor")],
            categories=[term(2, "SiteOne News")],
            site_terms_by_site_id={"2": {"categories": [term(2, "SiteTwo Sports")], "tags": []}},
        ),
        seq(
            ev("fetchTerms", taxonomy="category", siteId=1),
            ev("fetchTerms", taxonomy="category", siteId=2),
        ),
        {
            "taxonomyStore": {
                "terms": [
                    {"localId": 1, "localSiteId": 1, "remoteTermId": 2, "taxonomy": "category", "name": "SiteOne News"},
                    {"localId": 2, "localSiteId": 2, "remoteTermId": 2, "taxonomy": "category", "name": "SiteTwo Sports"},
                ]
            }
        },
        effects=[eff_fetch(1, "category", "view", 1), eff_fetch(2, "category", "view", 1)],
        invariants=["Fetching terms with identical remoteTermId=2 on two sites stores two distinct rows via auto-increment localId"],
    ),
    make_case(
        5, CP1,
        "multi_taxonomy_terms_do_not_collide_on_local_row_id",
        "taxonomy_store_isolation",
        given(
            s=site(local_id=1, site_id=101, role="editor"),
            categories=[term(5, "Reviews")],
            tags=[term(5, "reviews-tag")],
        ),
        seq(
            ev("fetchTerms", taxonomy="category", siteId=1),
            ev("fetchTerms", taxonomy="post_tag", siteId=1),
        ),
        {
            "taxonomyStore": {
                "terms": [
                    {"localId": 1, "localSiteId": 1, "remoteTermId": 5, "taxonomy": "category", "name": "Reviews"},
                    {"localId": 2, "localSiteId": 1, "remoteTermId": 5, "taxonomy": "post_tag", "name": "reviews-tag"},
                ]
            }
        },
        effects=[eff_fetch(1, "category", "view", 1), eff_fetch(1, "post_tag", "view", 1)],
        invariants=["Category and tag with identical remoteTermId=5 keep separate local rows without overwriting each other"],
    ),
    make_case(
        6, CP1,
        "created_term_uses_auto_local_id_and_maps_forbidden_create",
        "taxonomy_store_isolation",
        given(
            s=site(local_id=1, site_id=101, role="editor"),
            extra_sites=[site(local_id=2, site_id=202, role="author", manage_cats=False)],
            categories=[term(10, "Site1 Colliding")],
            local_terms=[
                {"id": 10, "localSiteId": 2, "remoteTermId": 99, "taxonomy": "category", "name": "Site2 Existing", "slug": "site2-existing", "parentRemoteId": 0}
            ],
            create_error_status=403,
        ),
        seq(
            ev("fetchTermsViaTermsViewModel", taxonomy="category", siteId=1),
            ev("createTaxonomyTerm", taxonomy="category", termName="Blocked", siteId=2),
        ),
        {
            "taxonomyStore": {
                "terms": [
                    {"localId": 10, "localSiteId": 2, "remoteTermId": 99, "taxonomy": "category", "name": "Site2 Existing"},
                    {"localId": 11, "localSiteId": 1, "remoteTermId": 10, "taxonomy": "category", "name": "Site1 Colliding"},
                ],
                "lastFetchError": {"type": "UNAUTHORIZED"},
            }
        },
        effects=[eff_fetch(1, "category", "edit", 1), eff_create(2, "category", "Blocked", 0)],
        invariants=["TermsViewModel leaves localId=0 on upsert so other site rows are preserved, and 403 createTerm maps to UNAUTHORIZED"],
    ),

    # CP2: Paginated post editor term picker
    make_case(
        7, CP2,
        "term_picker_auto_fetches_all_pages_and_sorts_hierarchy",
        "term_picker",
        given(
            s=site(role="author", manage_cats=False),
            page_size=2,
            categories=[
                term(1, "Zebra"),
                term(2, "Alpha"),
                term(3, "ChildBeta", parent=2),
                term(4, "GrandChild", parent=3),
                term(5, "Middle"),
            ],
        ),
        ev("openTermPicker", isCategories=True, selectedIds=[3]),
        {
            "termPicker": {
                "isLoading": False,
                "error": None,
                "terms": [
                    {"id": 2, "name": "Alpha", "level": 0, "isSelected": False},
                    {"id": 3, "name": "ChildBeta", "level": 1, "isSelected": True},
                    {"id": 4, "name": "GrandChild", "level": 2, "isSelected": False},
                    {"id": 5, "name": "Middle", "level": 0, "isSelected": False},
                    {"id": 1, "name": "Zebra", "level": 0, "isSelected": False},
                ],
            }
        },
        effects=[
            eff_fetch(1, "category", "view", 1),
            eff_fetch(1, "category", "view", 2),
            eff_fetch(1, "category", "view", 3),
        ],
        invariants=["TermSelectionViewModel automatically fetches all pages and renders sorted hierarchy levels"],
    ),
    make_case(
        8, CP2,
        "term_picker_mid_pagination_failure_keeps_partial_pages_and_warns",
        "term_picker",
        given(
            s=site(role="author", manage_cats=False),
            page_size=2,
            categories=[term(1, "First"), term(2, "Second"), term(3, "Third")],
            failing_fetch_pages=[2],
        ),
        ev("openTermPicker", isCategories=True, selectedIds=[]),
        {
            "termPicker": {
                "isLoading": False,
                "error": None,
                "terms": [
                    {"id": 1, "name": "First", "level": 0, "isSelected": False},
                    {"id": 2, "name": "Second", "level": 0, "isSelected": False},
                ],
            }
        },
        effects=[
            eff_fetch(1, "category", "view", 1),
            eff_fetch(1, "category", "view", 2),
            {"name": "showSnackbar", "message": "request_failed_message"},
        ],
        invariants=["Mid-pagination failure keeps fetched earlier pages, clears error, and emits snackbar warning"],
    ),
    make_case(
        9, CP2,
        "term_picker_first_page_failure_shows_error_and_retry_recovers",
        "term_picker",
        given(
            s=site(role="author", manage_cats=False),
            page_size=2,
            categories=[term(1, "Alpha"), term(2, "Beta"), term(3, "Gamma")],
            failing_fetch_pages=[1],
        ),
        seq(
            ev("openTermPicker", isCategories=True, selectedIds=[]),
            ev("serverConfigure", failingFetchPages=[]),
            ev("pickerRetry"),
        ),
        {
            "termPicker": {
                "isLoading": False,
                "error": None,
                "terms": [
                    {"id": 1, "name": "Alpha", "level": 0},
                    {"id": 2, "name": "Beta", "level": 0},
                    {"id": 3, "name": "Gamma", "level": 0},
                ],
            }
        },
        effects=[
            eff_fetch(1, "category", "view", 1),
            eff_fetch(1, "category", "view", 1),
            eff_fetch(1, "category", "view", 2),
        ],
        invariants=["First-page failure sets error state; retry clears error and loads all pages"],
    ),
    make_case(
        10, CP2,
        "term_picker_search_filters_all_pages_and_cancels_stale_load",
        "term_picker",
        given(
            s=site(role="author", manage_cats=False),
            page_size=2,
            defer=True,
            categories=[
                term(1, "Unrelated"),
                term(2, "Tech Parent"),
                term(3, "Tech News", parent=2),
                term(4, "Tech Tips", parent=2),
            ],
        ),
        seq(
            ev("openTermPicker", isCategories=True, selectedIds=[]),
            ev("pickerSearch", query="te"),
            ev("clockAdvance", ms=500),
            ev("pickerSearch", query="tech"),
            ev("clockAdvance", ms=500),
            ev("serverRespondAll"),
        ),
        {
            "termPicker": {
                "isLoading": False,
                "isSearching": False,
                "searchQuery": "tech",
                "terms": [
                    {"id": 2, "name": "Tech Parent", "level": 0, "isSelected": False},
                    {"id": 3, "name": "Tech News", "level": 0, "isSelected": False},
                    {"id": 4, "name": "Tech Tips", "level": 0, "isSelected": False},
                ],
            }
        },
        effects=[
            eff_fetch(1, "category", "view", 1),
            eff_fetch(1, "category", "view", 1),
            eff_fetch(1, "category", "view", 2),
        ],
        invariants=["Queries under 3 chars are ignored; 3+ char debounced search cancels stale in-flight page load and renders flat matching results"],
    ),
    make_case(
        11, CP2,
        "term_picker_create_term_auto_selects_and_reloads_all_pages",
        "term_picker",
        given(
            s=site(role="editor"),
            page_size=2,
            categories=[term(1, "News"), term(2, "Tech"), term(3, "Travel")],
        ),
        seq(
            ev("openTermPicker", isCategories=True, selectedIds=[1]),
            ev("pickerOpenAddDialog"),
            ev("pickerConfirmAddTerm", termName="Design", parentId=2),
        ),
        {
            "termPicker": {
                "isLoading": False,
                "isCreating": False,
                "hasChanges": True,
                "selectedIds": [1, 4],
                "terms": [
                    {"id": 1, "name": "News", "level": 0, "isSelected": True},
                    {"id": 2, "name": "Tech", "level": 0, "isSelected": False},
                    {"id": 4, "name": "Design", "level": 1, "isSelected": True},
                    {"id": 3, "name": "Travel", "level": 0, "isSelected": False},
                ],
            }
        },
        effects=[
            eff_fetch(1, "category", "view", 1),
            eff_fetch(1, "category", "view", 2),
            eff_create(1, "category", "Design", 2),
            eff_fetch(1, "category", "view", 1),
            eff_fetch(1, "category", "view", 2),
        ],
        invariants=["Creating a term auto-selects the new term ID and reloads all pages"],
    ),
    make_case(
        12, CP2,
        "term_picker_preserves_multi_selection_across_search_and_refresh",
        "term_picker",
        given(
            s=site(role="author", manage_cats=False),
            page_size=2,
            tags=[term(10, "alpha"), term(11, "beta"), term(12, "gamma")],
        ),
        seq(
            ev("openTermPicker", isCategories=False, selectedIds=[10]),
            ev("pickerToggleTerm", termId=12),
            ev("pickerSearch", query="bet"),
            ev("clockAdvance", ms=500),
            ev("pickerToggleTerm", termId=11),
            ev("pickerSearch", query=""),
            ev("clockAdvance", ms=500),
            ev("pickerSave"),
        ),
        {
            "termPicker": {
                "hasChanges": True,
                "selectedIds": [10, 12, 11],
                "terms": [
                    {"id": 10, "name": "alpha", "level": 0, "isSelected": True},
                    {"id": 11, "name": "beta", "level": 0, "isSelected": True},
                    {"id": 12, "name": "gamma", "level": 0, "isSelected": True},
                ],
            }
        },
        effects=[
            eff_fetch(1, "post_tag", "view", 1),
            eff_fetch(1, "post_tag", "view", 2),
            eff_fetch(1, "post_tag", "view", 1),
            eff_fetch(1, "post_tag", "view", 1),
            eff_fetch(1, "post_tag", "view", 2),
            {"name": "finishWithSelection", "selectedIds": [10, 12, 11]},
        ],
        invariants=["Selected term IDs persist across search queries and refreshes and emit FinishWithSelection on save"],
    ),

    # CP3: Pre-publish Compose pill tags
    make_case(
        13, CP3,
        "prepublish_tags_loads_deduplicated_pills_and_reconciles_case_variants",
        "prepublish_tags",
        given(
            p=post(tag_names=["News", "travel", "news"]),
            tags=[term(1, "News"), term(2, "travel"), term(3, "tech")],
        ),
        seq(
            ev("openPrepublish"),
            ev("prepublishOpenTags"),
            ev("clockAdvance", ms=500),
        ),
        {
            "prepublish": {
                "currentScreen": "TAGS",
                "tagsScreen": {
                    "selectedTags": ["News", "travel"],
                    "suggestions": ["tech"],
                    "wereTagsChanged": False,
                },
            },
            "post": {
                "tagNames": ["News", "travel"],
            },
        },
        effects=[
            eff_fetch(1, "post_tag", "view", 1),
            eff_fetch(1, "post_tag", "view", 2),
            {"name": "updatePostTags", "tags": "News,travel"},
        ],
        invariants=["Initial case-variant duplicates are deduplicated case-preservingly into pills and reconciled on the post"],
    ),
    make_case(
        14, CP3,
        "prepublish_tags_comma_and_newline_input_inserts_trimmed_pills",
        "prepublish_tags",
        given(
            p=post(tag_names=[]),
            tags=[term(1, "compose"), term(2, "mobile")],
        ),
        seq(
            ev("openPrepublish"),
            ev("prepublishOpenTags"),
            ev("prepublishTagsTypeInput", text=" android , kotlin,\ncompose "),
            ev("prepublishTagsToolbarBack"),
        ),
        {
            "prepublish": {
                "currentScreen": "HOME",
                "homeTagsSummary": "android,kotlin,compose",
                "tagsScreen": {
                    "selectedTags": ["android", "kotlin", "compose"],
                    "currentFilter": "",
                    "wereTagsChanged": True,
                },
            },
            "post": {
                "tagNames": ["android", "kotlin", "compose"],
            },
        },
        effects=[
            eff_fetch(1, "post_tag", "view", 1),
            {"name": "analytics", "stat": "EDITOR_POST_TAGS_CHANGED"},
            {"name": "updatePostTags", "tags": "android,kotlin,compose"},
        ],
        invariants=["Comma and newline input splits and trims tokens into pills, commits pending input on back, and updates home summary"],
    ),
    make_case(
        15, CP3,
        "prepublish_tags_prevents_case_insensitive_duplicates_and_filters_suggestions",
        "prepublish_tags",
        given(
            p=post(tag_names=["Nature"]),
            tags=[term(1, "Nature"), term(2, "nature"), term(3, "Travel"), term(4, "Tech")],
        ),
        seq(
            ev("openPrepublish"),
            ev("prepublishOpenTags"),
            ev("prepublishTagsAddTag", tag="NATURE"),
            ev("prepublishTagsTypeInput", text="tr"),
        ),
        {
            "prepublish": {
                "currentScreen": "TAGS",
                "tagsScreen": {
                    "selectedTags": ["Nature"],
                    "suggestions": ["Travel"],
                    "currentFilter": "tr",
                    "wereTagsChanged": False,
                },
            }
        },
        effects=[
            eff_fetch(1, "post_tag", "view", 1),
            eff_fetch(1, "post_tag", "view", 2),
        ],
        absent=("updatePostTags",),
        invariants=["Case-insensitive duplicates are rejected and suggestions deduplicate case-insensitively excluding selected tags"],
    ),
    make_case(
        16, CP3,
        "prepublish_tags_remove_pill_and_backspace_last_pill",
        "prepublish_tags",
        given(
            p=post(tag_names=["alpha", "travel", "beta"]),
            tags=[term(1, "alpha"), term(2, "travel"), term(3, "beta")],
        ),
        seq(
            ev("openPrepublish"),
            ev("prepublishOpenTags"),
            ev("prepublishTagsRemoveTag", tag="travel"),
            ev("prepublishTagsBackspace"),
            ev("clockAdvance", ms=500),
        ),
        {
            "prepublish": {
                "currentScreen": "TAGS",
                "tagsScreen": {
                    "selectedTags": ["alpha"],
                    "suggestions": ["travel", "beta"],
                    "wereTagsChanged": True,
                },
            },
            "post": {
                "tagNames": ["alpha"],
            },
        },
        effects=[
            eff_fetch(1, "post_tag", "view", 1),
            eff_fetch(1, "post_tag", "view", 2),
            {"name": "updatePostTags", "tags": "alpha"},
        ],
        invariants=["Removing a specific chip and backspace on empty field remove the expected pills and persist remaining tags"],
    ),
    make_case(
        17, CP3,
        "prepublish_tags_burst_edits_throttle_and_drag_dismiss_commits_pending",
        "prepublish_tags",
        given(
            p=post(tag_names=[]),
        ),
        seq(
            ev("openPrepublish"),
            ev("prepublishOpenTags"),
            ev("prepublishTagsAddTag", tag="a"),
            ev("clockAdvance", ms=200),
            ev("prepublishTagsAddTag", tag="b"),
            ev("clockAdvance", ms=200),
            ev("prepublishTagsAddTag", tag="c"),
            ev("clockAdvance", ms=500),
            ev("prepublishTagsTypeInput", text="drafttag"),
            ev("prepublishDragDismiss"),
        ),
        {
            "prepublish": {
                "currentScreen": "CLOSED",
                "tagsScreen": {
                    "selectedTags": ["a", "b", "c", "drafttag"],
                    "wereTagsChanged": True,
                },
            },
            "post": {
                "tagNames": ["a", "b", "c", "drafttag"],
            },
        },
        effects=[
            eff_fetch(1, "post_tag", "view", 1),
            {"name": "updatePostTags", "tags": "a,b,c"},
            {"name": "updatePostTags", "tags": "a,b,c,drafttag"},
        ],
        invariants=["Burst edits within 500ms collapse into a single throttled write, and drag-dismiss commits and flushes pending text"],
    ),
    make_case(
        18, CP3,
        "prepublish_tags_reorder_same_set_reports_unchanged_without_analytics",
        "prepublish_tags",
        given(
            p=post(tag_names=["alpha", "beta"]),
        ),
        seq(
            ev("openPrepublish"),
            ev("prepublishOpenTags"),
            ev("prepublishTagsRemoveTag", tag="alpha"),
            ev("prepublishTagsAddTag", tag="alpha"),
            ev("prepublishTagsToolbarBack"),
        ),
        {
            "prepublish": {
                "currentScreen": "HOME",
                "homeTagsSummary": "beta,alpha",
                "tagsScreen": {
                    "selectedTags": ["beta", "alpha"],
                    "wereTagsChanged": False,
                },
            },
            "post": {
                "tagNames": ["beta", "alpha"],
            },
        },
        effects=[
            eff_fetch(1, "post_tag", "view", 1),
            {"name": "updatePostTags", "tags": "beta,alpha"},
        ],
        absent=("analytics",),
        invariants=["Removing and re-adding the same tag reports wereTagsChanged=false and skips EDITOR_POST_TAGS_CHANGED analytics"],
    ),

    # CP4: Remote-ID term deletion & failure surfacing
    make_case(
        19, CP4,
        "delete_term_uses_remote_id_when_local_id_differs",
        "term_delete",
        given(
            s=site(role="editor"),
            local_terms=[
                {"id": 2, "localSiteId": 1, "remoteTermId": 42, "taxonomy": "category", "name": "Guides", "slug": "guides", "parentRemoteId": 0}
            ],
            categories=[term(42, "Guides"), term(43, "News")],
        ),
        seq(
            ev("openCategoriesSettings"),
            ev("openCategoryDetail", remoteTermId=42),
            ev("deleteCategory", remoteTermId=42),
        ),
        {
            "taxonomyStore": {
                "lastDeleteError": None,
                "terms": [
                    {"localSiteId": 1, "remoteTermId": 43, "taxonomy": "category", "name": "News"},
                ],
            },
            "categoriesSettings": {
                "status": "CONTENT",
                "categoryIds": [43],
                "categoryNames": ["News"],
                "deleteStatus": "SUCCESS",
            },
        },
        effects=[
            eff_fetch(1, "category", "view", 1),
            eff_delete(1, "category", 42),
            eff_fetch(1, "category", "view", 1),
        ],
        invariants=["deleteTerm sends remoteTermId=42 rather than local row id=2 and refreshes category list"],
    ),
    make_case(
        20, CP4,
        "failed_category_deletion_emits_remove_term_error_and_keeps_list",
        "term_delete_errors",
        given(
            s=site(role="editor"),
            categories=[term(42, "Locked"), term(43, "News")],
            delete_returns_false_ids=[42],
        ),
        seq(
            ev("openCategoriesSettings"),
            ev("openCategoryDetail", remoteTermId=42),
            ev("deleteCategory", remoteTermId=42),
        ),
        {
            "taxonomyStore": {
                "lastDeleteError": {"type": "GENERIC_ERROR"},
                "terms": [
                    {"remoteTermId": 42, "name": "Locked"},
                    {"remoteTermId": 43, "name": "News"},
                ],
            },
            "categoriesSettings": {
                "status": "CONTENT",
                "categoryIds": [42, 43],
                "deleteStatus": "FAILURE",
                "deleteMessage": "deleting_cat_failed",
            },
        },
        effects=[
            eff_fetch(1, "category", "view", 1),
            eff_delete(1, "category", 42),
        ],
        invariants=["Failed category deletion emits REMOVE_TERM error, clears spinner to FAILURE, and keeps cached categories without refetching"],
    ),
    make_case(
        21, CP4,
        "failed_tag_deletion_surfaces_error_toast_without_local_removal",
        "term_delete_errors",
        given(
            s=site(role="author", manage_cats=False),
            tags=[term(51, "featured"), term(52, "release")],
            forbidden_delete_ids=[51],
        ),
        seq(
            ev("openTagsSettings"),
            ev("deleteTag", remoteTermId=51),
        ),
        {
            "taxonomyStore": {
                "lastDeleteError": {"type": "UNAUTHORIZED"},
                "terms": [
                    {"remoteTermId": 51, "taxonomy": "post_tag", "name": "featured"},
                    {"remoteTermId": 52, "taxonomy": "post_tag", "name": "release"},
                ],
            },
            "tagsSettings": {
                "isDeleting": False,
                "tagNames": ["featured", "release"],
                "lastError": "deleting_tag_failed",
            },
        },
        effects=[
            eff_fetch(1, "post_tag", "view", 1),
            eff_delete(1, "post_tag", 51),
            {"name": "showToast", "message": "deleting_tag_failed"},
        ],
        invariants=["403 tag deletion maps to UNAUTHORIZED, shows deleting_tag_failed toast, and keeps tag in store"],
    ),
    make_case(
        22, CP4,
        "delete_failure_while_losing_network_preserves_cached_categories",
        "term_delete_errors",
        given(
            s=site(role="editor"),
            defer=True,
            categories=[term(42, "Locked"), term(43, "News")],
            failing_delete_ids=[42],
        ),
        seq(
            ev("openCategoriesSettings"),
            ev("serverRespondAll"),
            ev("openCategoryDetail", remoteTermId=42),
            ev("deleteCategory", remoteTermId=42),
            ev("networkChanged", available=False),
            ev("serverRespondAll"),
        ),
        {
            "categoriesSettings": {
                "status": "CONTENT",
                "categoryIds": [42, 43],
                "deleteStatus": "FAILURE",
                "deleteMessage": "deleting_cat_failed",
            },
        },
        effects=[
            eff_fetch(1, "category", "view", 1),
            eff_delete(1, "category", 42),
        ],
        invariants=["Rejected deletion when offline must not trigger refetch that replaces Content with NoConnection"],
    ),
    make_case(
        23, CP4,
        "failed_delete_recovery_on_retry_succeeds_after_server_recovers",
        "term_delete_recovery",
        given(
            s=site(role="editor"),
            categories=[term(42, "Temporary"), term(43, "Keep")],
            failing_delete_ids=[42],
        ),
        seq(
            ev("openCategoriesSettings"),
            ev("openCategoryDetail", remoteTermId=42),
            ev("deleteCategory", remoteTermId=42),
            ev("serverConfigure", failingDeleteTermIds=[]),
            ev("deleteCategory", remoteTermId=42),
        ),
        {
            "taxonomyStore": {
                "lastDeleteError": None,
                "terms": [
                    {"remoteTermId": 43, "name": "Keep"},
                ],
            },
            "categoriesSettings": {
                "status": "CONTENT",
                "categoryIds": [43],
                "deleteStatus": "SUCCESS",
            },
        },
        effects=[
            eff_fetch(1, "category", "view", 1),
            eff_delete(1, "category", 42),
            eff_delete(1, "category", 42),
            eff_fetch(1, "category", "view", 1),
        ],
        invariants=["Retrying category delete after server recovery succeeds via remoteTermId and updates list"],
    ),

    # CP5: End-to-end draft-to-publish taxonomy sync
    make_case(
        24, CP5,
        "prepublish_sheet_fetches_tags_with_view_context_and_updates_home_summary",
        "e2e_prepublish",
        given(
            s=site(role="author", manage_cats=False),
            p=post(tag_names=["news"]),
            tags=[term(1, "news"), term(2, "mobile"), term(3, "design")],
        ),
        seq(
            ev("openPrepublish"),
            ev("prepublishOpenTags"),
            ev("prepublishTagsAddTag", tag="launch"),
            ev("prepublishTagsAddTag", tag="mobile"),
            ev("prepublishTagsToolbarBack"),
        ),
        {
            "taxonomyStore": {
                "lastFetchError": None,
            },
            "prepublish": {
                "currentScreen": "HOME",
                "homeTagsSummary": "news,launch,mobile",
                "tagsScreen": {
                    "selectedTags": ["news", "launch", "mobile"],
                    "wereTagsChanged": True,
                },
            },
            "post": {
                "tagNames": ["news", "launch", "mobile"],
            },
        },
        effects=[
            eff_fetch(1, "post_tag", "view", 1),
            eff_fetch(1, "post_tag", "view", 2),
            {"name": "analytics", "stat": "EDITOR_POST_TAGS_CHANGED"},
            {"name": "updatePostTags", "tags": "news,launch,mobile"},
        ],
        invariants=["Opening prepublish on Author site fetches tags in view context and updates home summary on back"],
    ),
    make_case(
        25, CP5,
        "prepublish_device_back_commits_pending_tag_before_publish",
        "e2e_prepublish",
        given(
            s=site(role="author", manage_cats=False),
            p=post(local_id=10, remote_id=101, tag_names=["news"]),
            tags=[term(1, "news")],
        ),
        seq(
            ev("openPrepublish"),
            ev("prepublishOpenTags"),
            ev("prepublishTagsTypeInput", text="release"),
            ev("prepublishDeviceBack"),
            ev("prepublishPublish"),
        ),
        {
            "prepublish": {
                "currentScreen": "CLOSED",
                "homeTagsSummary": "news,release",
            },
            "post": {
                "status": "publish",
                "tagNames": ["news", "release"],
                "isSynced": True,
            },
        },
        effects=[
            eff_fetch(1, "post_tag", "view", 1),
            {"name": "analytics", "stat": "EDITOR_POST_TAGS_CHANGED"},
            {"name": "updatePostTags", "tags": "news,release"},
            {"name": "analytics", "stat": "EDITOR_POST_PUBLISH_NOW_TAPPED"},
            {"name": "publishPost", "postId": 101, "status": "publish", "categoryIds": [], "tagNames": ["news", "release"]},
        ],
        invariants=["Device back on TAGS commits pending text before returning HOME and publishing the post"],
    ),
    make_case(
        26, CP5,
        "editor_term_picker_to_post_settings_and_remote_sync",
        "e2e_term_sync",
        given(
            s=site(role="editor"),
            page_size=2,
            p=post(local_id=10, remote_id=101, category_ids=[1]),
            categories=[term(1, "News"), term(2, "Tech"), term(3, "Travel")],
        ),
        seq(
            ev("openTermPicker", isCategories=True, selectedIds=[1]),
            ev("pickerOpenAddDialog"),
            ev("pickerConfirmAddTerm", termName="Guides", parentId=2),
            ev("pickerToggleTerm", termId=3),
            ev("pickerSave"),
            ev("applyPickerSelectionToPost", syncRemote=True),
        ),
        {
            "termPicker": {
                "selectedIds": [1, 4, 3],
                "hasChanges": True,
            },
            "post": {
                "categoryIds": [1, 4, 3],
                "isSynced": True,
            },
        },
        effects=[
            eff_fetch(1, "category", "view", 1),
            eff_fetch(1, "category", "view", 2),
            eff_create(1, "category", "Guides", 2),
            eff_fetch(1, "category", "view", 1),
            eff_fetch(1, "category", "view", 2),
            {"name": "finishWithSelection", "selectedIds": [1, 4, 3]},
            {"name": "publishPost", "postId": 101, "status": "draft", "categoryIds": [1, 4, 3], "tagNames": []},
        ],
        invariants=["Term picker multi-page selection + new category creation syncs cleanly back to the post"],
    ),
    make_case(
        27, CP5,
        "multi_site_taxonomy_sync_isolates_stores_during_prepublish_and_publish",
        "e2e_multi_site",
        given(
            s=site(local_id=1, site_id=101, role="author", manage_cats=False),
            extra_sites=[site(local_id=2, site_id=202, role="editor")],
            p=post(local_id=10, local_site_id=1, remote_id=101, category_ids=[2], tag_names=["alpha"]),
            categories=[term(2, "Site1 News")],
            tags=[term(2, "site1-tag")],
            site_terms_by_site_id={"2": {"categories": [term(2, "Site2 Tech")], "tags": [term(2, "site2-tag")]}},
        ),
        seq(
            ev("fetchTerms", taxonomy="category", siteId=1),
            ev("fetchTerms", taxonomy="category", siteId=2),
            ev("openPrepublish"),
            ev("prepublishOpenTags"),
            ev("prepublishTagsAddTag", tag="beta"),
            ev("prepublishDeviceBack"),
            ev("prepublishPublish"),
        ),
        {
            "taxonomyStore": {
                "terms": [
                    {"localId": 1, "localSiteId": 1, "remoteTermId": 2, "taxonomy": "category", "name": "Site1 News"},
                    {"localId": 2, "localSiteId": 2, "remoteTermId": 2, "taxonomy": "category", "name": "Site2 Tech"},
                    {"localId": 3, "localSiteId": 1, "remoteTermId": 2, "taxonomy": "post_tag", "name": "site1-tag"},
                ]
            },
            "prepublish": {
                "currentScreen": "CLOSED",
                "homeCategoriesSummary": "Site1 News",
                "homeTagsSummary": "alpha,beta",
            },
            "post": {
                "status": "publish",
                "categoryIds": [2],
                "tagNames": ["alpha", "beta"],
                "isSynced": True,
            },
        },
        effects=[
            eff_fetch(1, "category", "view", 1),
            eff_fetch(2, "category", "view", 1),
            eff_fetch(1, "post_tag", "view", 1),
            {"name": "analytics", "stat": "EDITOR_POST_TAGS_CHANGED"},
            {"name": "updatePostTags", "tags": "alpha,beta"},
            {"name": "analytics", "stat": "EDITOR_POST_PUBLISH_NOW_TAPPED"},
            {"name": "publishPost", "postId": 101, "status": "publish", "categoryIds": [2], "tagNames": ["alpha", "beta"]},
        ],
        invariants=["Multi-site and multi-taxonomy stores remain isolated while resolving categories and publishing tags"],
    ),
    make_case(
        28, CP5,
        "end_to_end_draft_tags_picker_delete_error_recovery_and_publish",
        "e2e_workflow",
        given(
            s=site(role="editor"),
            page_size=2,
            p=post(local_id=10, remote_id=101, category_ids=[10], tag_names=["Alpha", "alpha"]),
            categories=[term(10, "Updates"), term(11, "DraftCat"), term(12, "Guides")],
            tags=[term(20, "Alpha"), term(21, "Beta")],
            failing_delete_ids=[11],
        ),
        seq(
            ev("openPrepublish"),
            ev("prepublishOpenTags"),
            ev("clockAdvance", ms=500),
            ev("prepublishTagsAddTag", tag="Beta"),
            ev("prepublishDeviceBack"),
            ev("openTermPicker", isCategories=True, selectedIds=[10]),
            ev("pickerToggleTerm", termId=12),
            ev("pickerSave"),
            ev("applyPickerSelectionToPost", syncRemote=False),
            ev("openCategoriesSettings"),
            ev("openCategoryDetail", remoteTermId=11),
            ev("deleteCategory", remoteTermId=11),
            ev("serverConfigure", failingDeleteTermIds=[]),
            ev("deleteCategory", remoteTermId=11),
            ev("prepublishPublish"),
        ),
        {
            "categoriesSettings": {
                "status": "CONTENT",
                "categoryIds": [10, 12],
                "deleteStatus": "SUCCESS",
            },
            "prepublish": {
                "currentScreen": "CLOSED",
                "homeTagsSummary": "Alpha,Beta",
            },
            "post": {
                "status": "publish",
                "categoryIds": [10, 12],
                "tagNames": ["Alpha", "Beta"],
                "isSynced": True,
            },
        },
        effects=[
            eff_fetch(1, "post_tag", "view", 1),
            {"name": "updatePostTags", "tags": "Alpha"},
            {"name": "analytics", "stat": "EDITOR_POST_TAGS_CHANGED"},
            {"name": "updatePostTags", "tags": "Alpha,Beta"},
            eff_fetch(1, "category", "view", 1),
            eff_fetch(1, "category", "view", 2),
            {"name": "finishWithSelection", "selectedIds": [10, 12]},
            eff_fetch(1, "category", "view", 1),
            eff_fetch(1, "category", "view", 2),
            eff_delete(1, "category", 11),
            eff_delete(1, "category", 11),
            eff_fetch(1, "category", "view", 1),
            {"name": "analytics", "stat": "EDITOR_POST_PUBLISH_NOW_TAPPED"},
            {"name": "publishPost", "postId": 101, "status": "publish", "categoryIds": [10, 12], "tagNames": ["Alpha", "Beta"]},
        ],
        invariants=["Full workflow deduplicates tags, picks categories across pages, recovers failed category delete, and publishes synced post"],
    ),
]


def main() -> int:
    proj_dir = ROOT / "benchmark_projects/wordpress-android"
    task_dir = proj_dir / "tasks" / TASK_ID
    mig_dir = proj_dir / "migrations" / TASK_ID
    (mig_dir / "canonical").mkdir(parents=True, exist_ok=True)
    (mig_dir / "android").mkdir(parents=True, exist_ok=True)
    (mig_dir / "arkts").mkdir(parents=True, exist_ok=True)
    (mig_dir / "provenance").mkdir(parents=True, exist_ok=True)
    task_dir.mkdir(parents=True, exist_ok=True)

    contract = {
        "schemaVersion": 1,
        "taskId": TASK_ID,
        "description": "WordPress pre-publish Compose pill tags and wordpress-rs taxonomies, 27.1 -> 27.6",
        "cases": CASES,
        "checkpoints": CHECKPOINTS,
        "owner": "evaluator",
    }
    draft = {
        "schemaVersion": 1,
        "taskId": TASK_ID,
        "owner": "evaluator",
        "description": contract["description"],
        "cases": CASES,
    }
    (mig_dir / "provenance/transitions.draft.json").write_text(
        json.dumps(draft, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )

    contract_text = json.dumps(contract, ensure_ascii=False, indent=2) + "\n"
    (task_dir / "transitions.json").write_text(contract_text, encoding="utf-8")
    (mig_dir / "canonical/transitions.json").write_text(contract_text, encoding="utf-8")

    ui_actions = {
        "openPrepublish": {"type": "click", "targetId": "wp_open_prepublish"},
        "prepublishOpenTags": {"type": "click", "targetId": "prepublish_tags_row"},
        "prepublishPublish": {"type": "click", "targetId": "prepublish_publish_btn"},
        "prepublishDragDismiss": {"type": "click", "targetId": "prepublish_sheet_dismiss"},
        "prepublishTagsToolbarBack": {"type": "click", "targetId": "prepublish_tags_toolbar_back"},
        "prepublishDeviceBack": {"type": "key", "keyCode": "BACK"},
        "prepublishTagsTypeInput": {"type": "inputText", "targetId": "prepublish_tags_input", "field": "text"},
        "prepublishTagsAddTag": {
            "type": "clickOrInputThenClick",
            "targetId": "prepublish_tag_suggestion_{tag}",
            "inputTargetId": "prepublish_tags_input",
            "field": "tag",
            "submitTargetId": "prepublish_tags_add_btn",
        },
        "prepublishTagsRemoveTag": {"type": "click", "targetId": "prepublish_tag_chip_remove_{tag}"},
        "prepublishTagsBackspace": {"type": "key", "keyCode": "DEL", "focusTargetId": "prepublish_tags_input"},
        "pickerToggleTerm": {"type": "click", "targetId": "picker_term_row_{termId}"},
        "pickerSearch": {
            "type": "inputText",
            "targetId": "picker_search_input",
            "field": "query",
            "clearButtonId": "picker_search_clear_btn",
        },
        "pickerRetry": {"type": "click", "targetId": "picker_retry_btn"},
        "pickerOpenAddDialog": {"type": "click", "targetId": "picker_add_term_btn"},
        "pickerConfirmAddTerm": {
            "type": "sequence",
            "actions": [
                {"type": "inputText", "targetId": "picker_add_name_input", "field": "termName"},
                {"type": "optionalClick", "targetId": "picker_add_parent_{parentId}", "whenField": "parentId"},
                {"type": "click", "targetId": "picker_add_confirm_btn"},
            ],
        },
        "pickerSave": {"type": "click", "targetId": "picker_save_btn"},
        "deleteCategory": {"type": "click", "targetId": "category_delete_btn"},
        "deleteTag": {"type": "click", "targetId": "tag_delete_btn_{remoteTermId}"},
    }

    android_bindings = {
        "schemaVersion": 1,
        "taskId": TASK_ID,
        "canonicalContract": "../canonical/transitions.json",
        "platform": "android",
        "observationMode": "runtime_state_transition",
        "bindingVariant": "kit_v2_owner",
        "applicationId": APP_ID,
        "ownerClass": "org.wordpress.android.benchmark.PrepublishTagsOwner",
        "uiInteractionMode": "real_ui",
        "uiActions": ui_actions,
        "cases": CASES,
        "checkpoints": CHECKPOINTS,
    }
    (mig_dir / "android/bindings.json").write_text(
        json.dumps(android_bindings, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )

    arkts_bindings = {
        "schemaVersion": 1,
        "taskId": TASK_ID,
        "canonicalContract": "../canonical/transitions.json",
        "platform": "arkts",
        "observationMode": "runtime_state_transition",
        "bindingVariant": "kit_v2_owner",
        "bundleName": APP_ID,
        "ownerClass": "PrepublishTagsOwner",
        "ownerImport": "../benchmark/PrepublishTagsOwner",
        "uiInteractionMode": "real_ui",
        "uiActions": ui_actions,
        "cases": CASES,
        "checkpoints": CHECKPOINTS,
    }
    (mig_dir / "arkts/bindings.json").write_text(
        json.dumps(arkts_bindings, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )

    public_cases = [
        "pt_001_author_role_fetches_categories_with_view_context",
        "pt_007_term_picker_auto_fetches_all_pages_and_sorts_hierarchy",
        "pt_014_prepublish_tags_comma_and_newline_input_inserts_trimmed_pills",
    ]
    task_json = {
        "schemaVersion": 1,
        "projectId": "wordpress-android",
        "taskId": TASK_ID,
        "title": "Pre-publish Compose pill tags and wordpress-rs taxonomies",
        "status": "calibrating",
        "android": {
            "repository": "https://github.com/wordpress-mobile/WordPress-Android.git",
            "baseRef": BASE_REF,
            "baseCommit": BASE_COMMIT,
            "finalRef": FINAL_REF,
            "finalCommit": FINAL_COMMIT,
        },
        "functionalAreas": [
            "taxonomy_fetch",
            "taxonomy_errors",
            "taxonomy_store_isolation",
            "term_picker",
            "prepublish_tags",
            "term_delete",
            "term_delete_errors",
            "term_delete_recovery",
            "e2e_prepublish",
            "e2e_term_sync",
            "e2e_multi_site",
            "e2e_workflow",
        ],
        "handoff": {
            "requirement": "requirement.md",
            "evidence": "evidence.json",
            "transitions": "transitions.json",
            "integrationContract": "integration_contract.md",
        },
        "publicScenarioCaseIds": public_cases,
        "agentInputPolicy": {
            "revision": 1,
            "publicScenarios": "examples only",
            "hiddenScenarios": len(CASES) - len(public_cases),
            "reason": "built with hidden scenarios from the start",
        },
        "construction": "kit-v2: focused ports of upstream 27.1 and 27.6 taxonomy REST client, TaxonomyStore, TermSelectionViewModel, PrepublishingTagsViewModel/PrepublishingViewModel, CategoriesListViewModel/CategoryDetailViewModel/SiteSettingsTagListController, and TermsViewModel behind fixture leaves; ArkTS ports the same code.",
        "branchException": {
            "baseIsAncestorOfFinal": True,
            "mergeBase": BASE_COMMIT,
            "explanation": f"In _sources/wordpress-android, git merge-base {BASE_REF} {FINAL_REF} equals {BASE_REF} ({BASE_COMMIT}), so {BASE_REF} is an ancestor of {FINAL_REF} ({FINAL_COMMIT}). Commits 88310c23a3d, c068b427beb, 4e4662a04ed, 670d7e2f711, and 6d315471409 all land between {BASE_REF} and {FINAL_REF}.",
        },
        "checkpoints": CHECKPOINTS,
    }
    (task_dir / "task.json").write_text(
        json.dumps(task_json, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
    print(f"Emitted {len(CASES)} cases across {len(CHECKPOINTS)} checkpoints.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
