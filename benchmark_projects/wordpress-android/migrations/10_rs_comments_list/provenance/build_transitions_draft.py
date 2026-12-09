#!/usr/bin/env python3
"""Author the canonical transition draft for WordPress 10_rs_comments_list (26.9 -> 27.0).

Expected values are derived by hand from the upstream 27.0 sources: CommentsRsListViewModel.kt (tabs, paging with
generations, dedupe and auto-advance, search pipeline, selection, batch moderation, errors), CommentsRsListUiState.kt
(batch actions per tab, enablement, confirmation), CommentsRsListTab.kt (status queries), CommentsRsDataSource.kt,
CommentBrowsingSession.kt and ExperimentalFeatures.kt.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

TASK = "10_rs_comments_list"


def c(cid, author, content, status, post):
    return {"id": cid, "author": author, "content": content, "status": status, "postId": post}


COMMENTS = [
    c(101, "Ana", "Great post", "approved", 11),
    c(102, "Ben", "Is this still valid?", "hold", 11),
    c(103, "Cara", "Thanks for the guide", "approved", 12),
    c(104, "Dan", "buy cheap pills", "spam", 12),
    c(105, "Eve", "Old remark", "trash", 13),
    c(106, "Finn", "Another question", "hold", 13),
    c(107, "Gus", "Nice photos", "approved", 14),
    c(108, "Hal", "Guide update please", "approved", 14),
]


def given(defer=False, failing=(), network=True):
    return {"site": {"id": 7, "url": "https://example.blog"}, "experimentalFeatures": ["rs_unified_comments"], "network": network,
            "server": {"pageSize": 3, "deferResponses": defer, "failingCommentIds": list(failing), "comments": COMMENTS}}


def ev(name, **fields):
    return {"name": name, **fields}


def seq(*steps):
    return {"name": "commentsSequence", "steps": list(steps)}


OPEN = ev("openComments")


def lst(status, page=1, search=None):
    return {"name": "listComments", "status": status, "search": search, "page": page}


def upd(cid, status):
    return {"name": "updateComment", "commentId": cid, "status": status}


def tab(ids, can_more=None, **flags):
    row = {"commentIds": ids, "isLoading": False}
    if can_more is not None:
        row["canLoadMore"] = can_more
    row.update(flags)
    return row


EVIDENCE = {
    "androidProductionFinal": [
        "WordPress/src/main/java/org/wordpress/android/ui/commentsrs/CommentsRsListViewModel.kt",
        "WordPress/src/main/java/org/wordpress/android/ui/commentsrs/CommentsRsListUiState.kt",
        "WordPress/src/main/java/org/wordpress/android/ui/commentsrs/CommentsRsListTab.kt",
        "WordPress/src/main/java/org/wordpress/android/ui/commentsrs/CommentBrowsingSession.kt",
        "WordPress/src/main/java/org/wordpress/android/ui/comments/unified/CommentsRsDataSource.kt",
        "WordPress/src/main/java/org/wordpress/android/ui/prefs/experimentalfeatures/ExperimentalFeatures.kt",
    ],
    "upstreamCommits": ["ae87e14e21e", "3a5f5794cc2", "e23d0583529", "4c38cbecff9"],
}


def case(n, key, area, g, event, state, effects=(), absent=(), invariants=()):
    expected = {"state": state, "effects": list(effects)}
    if absent:
        expected["absentEffects"] = list(absent)
    return {"traceSchemaVersion": 2, "caseId": f"rc_{n:03d}_{key}", "key": key, "functionalArea": area,
            "given": g, "event": event, "expected": expected,
            "invariants": list(invariants) or [f"{key} is observed through the production comments screen owner after the real events"],
            "polarity": {"base": "semantic_fail", "final": "positive"}, "evidence": EVIDENCE}


SEARCHED = [OPEN, ev("openSearch"), ev("typeSearch", query="gu"), ev("clockAdvance", ms=300),
            ev("typeSearch", query="gui"), ev("clockAdvance", ms=249), ev("clockAdvance", ms=1)]

CASES = [
    case(1, "experimental_list_loads_first_page_of_all", "first_page", given(), OPEN,
         {"screen": "rs", "rs": {"currentTab": "ALL", "tabs": {"ALL": tab([101, 102, 103], True, isRefreshing=False, error=None)}}},
         effects=[lst("all")],
         invariants=["with the experimental feature on, the comments screen loads approved and pending comments through wordpress-rs"]),
    case(2, "load_more_appends_next_page", "paging", given(), seq(OPEN, ev("scrollToEnd", tab="ALL")),
         {"rs": {"tabs": {"ALL": tab([101, 102, 103, 106, 107, 108], False, isLoadingMore=False)}}},
         effects=[lst("all"), lst("all", 2)],
         invariants=["the next page uses the cursor returned with the previous one", "the last page disables loading more"]),
    case(3, "shifted_page_is_deduplicated", "paging", given(),
         seq(OPEN, ev("serverInsertComment", comment=c(100, "Ivy", "Fresh comment", "approved", 15)), ev("scrollToEnd", tab="ALL")),
         {"rs": {"tabs": {"ALL": tab([101, 102, 103, 106, 107], True)}}},
         effects=[lst("all"), lst("all", 2)],
         invariants=["a comment that shifted onto the next page server-side is not listed twice"]),
    case(4, "page_without_new_rows_auto_advances", "paging", given(),
         seq(OPEN, ev("serverInsertComment", comment=c(99, "Jo", "New one", "approved", 15)),
             ev("serverInsertComment", comment=c(98, "Kai", "Newer", "hold", 15)),
             ev("serverInsertComment", comment=c(97, "Lu", "Newest", "approved", 15)), ev("scrollToEnd", tab="ALL")),
         {"rs": {"tabs": {"ALL": tab([101, 102, 103, 106, 107, 108], False, isLoadingMore=False)}}},
         effects=[lst("all"), lst("all", 2), lst("all", 3)],
         invariants=["a page that adds no rows immediately loads the following one, since scrolling cannot trigger it again"]),
    case(5, "load_more_landing_after_refresh_is_discarded", "paging_concurrency", given(defer=True),
         seq(OPEN, ev("serverRespond", index=0), ev("scrollToEnd", tab="ALL"), ev("pullToRefresh", tab="ALL"),
             ev("serverRespond", index=1), ev("serverRespond", index=0)),
         {"rs": {"tabs": {"ALL": tab([101, 102, 103], True, isLoadingMore=False, isRefreshing=False)}}},
         effects=[lst("all"), lst("all", 2), lst("all")],
         invariants=["a next page requested before a refresh replaced the list is dropped instead of appended to the new list"]),
    case(6, "refresh_while_first_page_in_flight_is_ignored", "paging_concurrency", given(defer=True),
         seq(OPEN, ev("pullToRefresh", tab="ALL"), ev("serverRespondAll")),
         {"rs": {"tabs": {"ALL": tab([101, 102, 103], True, isRefreshing=False)}}},
         effects=[lst("all")],
         invariants=["a refresh does not duplicate a first-page request that is still in flight"]),
    case(7, "search_waits_for_three_characters_and_debounce", "search", given(), seq(*SEARCHED),
         {"rs": {"isSearchActive": True, "searchQuery": "gui", "tabs": {"ALL": tab([103, 108], False)}}},
         effects=[lst("all"), lst("all", search="gui")],
         invariants=["queries shorter than three characters never search", "a search runs 250 ms after the last edit, on the current tab"]),
    case(8, "short_query_clears_list_without_searching", "search", given(),
         seq(OPEN, ev("openSearch"), ev("typeSearch", query="gu"), ev("clockAdvance", ms=1000)),
         {"rs": {"isSearchActive": True, "searchQuery": "gu", "tabs": {}}},
         effects=[lst("all")],
         invariants=["opening search empties the list until a searchable query is typed"]),
    case(9, "whitespace_edit_keeps_results", "search", given(),
         seq(*SEARCHED, ev("typeSearch", query="gui  "), ev("clockAdvance", ms=500)),
         {"rs": {"searchQuery": "gui  ", "tabs": {"ALL": tab([103, 108], False)}}},
         effects=[lst("all"), lst("all", search="gui")],
         invariants=["trailing whitespace neither clears nor re-runs the search"]),
    case(10, "closing_search_restores_tab_immediately", "search", given(),
         seq(*SEARCHED, ev("closeSearch", tab="ALL")),
         {"rs": {"isSearchActive": False, "searchQuery": "", "tabs": {"ALL": tab([101, 102, 103], True)}}},
         effects=[lst("all"), lst("all", search="gui"), lst("all")],
         invariants=["closing search reloads the unfiltered tab without waiting for the debounce"]),
    case(11, "selection_actions_depend_on_tab_and_status", "selection", given(),
         seq(OPEN, ev("longPressComment", commentId=101)),
         {"rs": {"selectedIds": [101], "selectionActions": [
             {"action": "APPROVE", "enabled": False}, {"action": "UNAPPROVE", "enabled": True},
             {"action": "SPAM", "enabled": True}, {"action": "TRASH", "enabled": True}]}},
         effects=[lst("all")],
         invariants=["the All tab offers approve, unapprove, spam and trash", "approve is disabled when nothing selected is pending"]),
    case(12, "tab_change_clears_selection", "selection", given(),
         seq(OPEN, ev("longPressComment", commentId=101), ev("selectTab", tab="PENDING")),
         {"rs": {"currentTab": "PENDING", "selectedIds": [], "selectionActions": [],
                 "tabs": {"ALL": tab([101, 102, 103]), "PENDING": tab([102, 106], False)}}},
         effects=[lst("all"), lst("hold")],
         invariants=["moving to another tab ends selection mode", "the Pending tab queries held comments"]),
    case(13, "trash_needs_confirmation_then_moderates_and_refreshes", "batch_moderation", given(),
         seq(OPEN, ev("longPressComment", commentId=101), ev("longPressComment", commentId=103), ev("batchAction", action="TRASH", tab="ALL"),
             ev("confirmPendingAction", tab="ALL")),
         {"rs": {"selectedIds": [], "pendingConfirmation": None, "tabs": {"ALL": tab([102, 106, 107], True, isRefreshing=False)}}},
         effects=[lst("all"), upd(101, "trash"), upd(103, "trash"), lst("all")],
         invariants=["trashing asks for confirmation first", "after moderation every loaded tab is refreshed"]),
    case(14, "dismissed_confirmation_keeps_selection", "batch_moderation", given(),
         seq(OPEN, ev("longPressComment", commentId=101), ev("batchAction", action="TRASH", tab="ALL"), ev("dismissPendingAction")),
         {"rs": {"selectedIds": [101], "pendingConfirmation": None}},
         effects=[lst("all")], absent=("updateComment",),
         invariants=["dismissing the confirmation changes nothing and keeps the selection"]),
    case(15, "partial_failure_reselects_failed_comments", "batch_moderation_failure", given(failing=[103]),
         seq(OPEN, ev("longPressComment", commentId=102), ev("longPressComment", commentId=103), ev("longPressComment", commentId=106),
             ev("batchAction", action="UNAPPROVE", tab="ALL")),
         {"rs": {"selectedIds": [103]}},
         effects=[lst("all"), upd(102, "hold"), upd(103, "hold"), upd(106, "hold"),
                  {"name": "snackbar", "message": "comments_rs_moderation_failed_multiple", "args": [1, 3]}, lst("all")],
         invariants=["one snackbar reports how many comments failed", "the failed comments are selected again so the action can be retried"]),
    case(16, "offline_batch_action_is_blocked", "batch_moderation_failure", given(),
         seq(OPEN, ev("longPressComment", commentId=102), ev("networkChanged", available=False), ev("batchAction", action="APPROVE", tab="ALL")),
         {"rs": {"selectedIds": [102]}},
         effects=[lst("all"), {"name": "snackbar", "message": "no_network_message"}], absent=("updateComment",),
         invariants=["without network nothing is sent and the selection is kept"]),
    case(17, "delete_from_trash_refreshes_every_loaded_tab", "batch_moderation", given(),
         seq(OPEN, ev("selectTab", tab="TRASHED"), ev("longPressComment", commentId=105), ev("batchAction", action="DELETE", tab="TRASHED"),
             ev("confirmPendingAction", tab="TRASHED")),
         {"rs": {"currentTab": "TRASHED", "tabs": {"ALL": tab([101, 102, 103]), "TRASHED": tab([], False)}}},
         effects=[lst("all"), lst("trash"), {"name": "deleteComment", "commentId": 105}, lst("all"), lst("trash")],
         invariants=["deleting permanently is confirmed then sent as a delete", "both loaded tabs are refreshed"]),
    case(18, "opening_comment_seeds_browsing_session", "detail_navigation", given(),
         seq(OPEN, ev("tapComment", commentId=102)),
         {"rs": {"browsingSession": {"commentIds": [101, 102, 103], "hasNextPage": True}}},
         effects=[lst("all"), {"name": "openCommentDetail", "commentId": 102}],
         invariants=["the detail can swipe through the loaded comments and keep paging from the list's cursor"]),
    case(19, "refresh_error_keeps_rows_and_offers_retry", "errors", given(),
         seq(OPEN, ev("serverFailNextList", message="rest_forbidden"), ev("pullToRefresh", tab="ALL"), ev("snackbarAction")),
         {"rs": {"tabs": {"ALL": tab([101, 102, 103], True, isRefreshing=False, error=None)}}},
         effects=[lst("all"), lst("all"), {"name": "snackbar", "message": "rest_forbidden", "actionLabel": "retry"}, lst("all")],
         invariants=["a failed refresh keeps the rows on screen and shows the server message with a retry", "retry fetches the first page again"]),
    case(20, "first_load_error_shows_error_state", "errors", given(),
         seq(ev("serverFailNextList"), OPEN),
         {"rs": {"tabs": {"ALL": tab([], error="error_generic")}}},
         effects=[lst("all")],
         invariants=["an empty tab that fails to load shows a full-screen error with a generic message"]),
    case(21, "single_comment_moderation_failure_uses_singular_snackbar", "batch_moderation_failure", given(failing=[102]),
         seq(OPEN, ev("longPressComment", commentId=102), ev("batchAction", action="APPROVE", tab="ALL")),
         {"rs": {"selectedIds": [102]}},
         effects=[lst("all"), upd(102, "approved"),
                  {"name": "snackbar", "message": "comments_rs_moderation_failed_single", "args": []}, lst("all")],
         invariants=["a single failing comment uses the singular failure message and keeps that comment selected"]),
    case(22, "clear_selection_exits_selection_mode_without_moderating", "selection", given(),
         seq(OPEN, ev("longPressComment", commentId=101), ev("longPressComment", commentId=102), ev("clearSelection")),
         {"rs": {"selectedIds": [], "selectionActions": []}},
         effects=[lst("all")], absent=("updateComment", "deleteComment"),
         invariants=["clearing selection ends selection mode and clears available actions without sending updates"]),
    case(23, "tap_while_selecting_toggles_instead_of_opening_detail", "selection", given(),
         seq(OPEN, ev("longPressComment", commentId=101), ev("tapComment", commentId=102), ev("tapComment", commentId=101)),
         {"rs": {"selectedIds": [102], "browsingSession": None}},
         effects=[lst("all")], absent=("openCommentDetail",),
         invariants=["tapping rows while selection mode is active toggles selection instead of opening comment detail"]),
    case(24, "spam_tab_not_spam_moves_comment_and_refreshes_loaded_tabs", "batch_moderation", given(),
         seq(OPEN, ev("selectTab", tab="SPAM"), ev("longPressComment", commentId=104),
             ev("batchAction", action="NOT_SPAM", tab="SPAM")),
         {"rs": {"currentTab": "SPAM", "selectedIds": [],
                 "tabs": {"ALL": tab([101, 102, 103]), "SPAM": tab([], False)}}},
         effects=[lst("all"), lst("spam"), upd(104, "approved"), lst("all"), lst("spam")],
         invariants=["marking a spam comment as not spam approves it and refreshes every loaded tab"]),
    case(25, "switching_tabs_while_searching_queries_new_tab", "search", given(),
         seq(*SEARCHED, ev("selectTab", tab="PENDING")),
         {"rs": {"currentTab": "PENDING", "isSearchActive": True, "searchQuery": "gui",
                 "tabs": {"ALL": tab([103, 108], False), "PENDING": tab([], False)}}},
         effects=[lst("all"), lst("all", search="gui"), lst("hold", search="gui")],
         invariants=["switching tabs during an active search loads the new tab filtered by the active search query"]),
    case(26, "search_paging_appends_next_page_with_query", "search", given(),
         seq(OPEN,
             ev("serverInsertComment", comment=c(109, "Ira", "Guide tip", "approved", 15)),
             ev("serverInsertComment", comment=c(110, "Jax", "Guide faq", "approved", 15)),
             ev("openSearch"), ev("typeSearch", query="gui"), ev("clockAdvance", ms=250),
             ev("scrollToEnd", tab="ALL")),
         {"rs": {"isSearchActive": True, "searchQuery": "gui",
                 "tabs": {"ALL": tab([110, 109, 103, 108], False, isLoadingMore=False)}}},
         effects=[lst("all"), lst("all", search="gui"), lst("all", 2, search="gui")],
         invariants=["loading more inside an active search requests page 2 with the search query and appends matches"]),
]


UI_ACTIONS = {
    "openComments": {"type": "click", "targetId": "wp_open_comments_btn"},
    "selectTab": {"type": "click", "targetId": "comments_tab_{tab}"},
    "tapComment": {"type": "click", "targetId": "comment_row_{commentId}"},
    "longPressComment": {
        "type": "longClickOrInputThenClick",
        "targetId": "comment_row_{commentId}",
        "inputTargetId": "comments_select_id_input",
        "field": "commentId",
        "submitTargetId": "comments_select_id_btn",
    },
    "batchAction": {"type": "click", "targetId": "comments_batch_action_{action}"},
    "clearSelection": {"type": "click", "targetId": "comments_clear_selection_btn"},
    "openSearch": {"type": "click", "targetId": "comments_open_search_btn"},
    "typeSearch": {
        "type": "inputText",
        "targetId": "comments_search_input",
        "field": "query",
        "clearButtonId": "comments_search_clear_btn",
    },
    "closeSearch": {"type": "click", "targetId": "comments_close_search_btn"},
    "pullToRefresh": {"type": "click", "targetId": "comments_pull_refresh_btn"},
    "scrollToEnd": {"type": "click", "targetId": "comments_load_more_btn"},
    "confirmPendingAction": {"type": "click", "targetId": "comments_confirm_pending_btn"},
    "dismissPendingAction": {"type": "click", "targetId": "comments_dismiss_pending_btn"},
    "snackbarAction": {"type": "click", "targetId": "comments_snackbar_action_btn"},
}


def main() -> int:
    draft = {"schemaVersion": 1, "taskId": TASK, "owner": "evaluator",
             "description": "WordPress wordpress-rs comments list (experimental), 26.9 -> 27.0",
             "uiInteractionMode": "real_ui", "uiActions": UI_ACTIONS, "cases": CASES}
    out = Path(sys.argv[1]) if len(sys.argv) > 1 else Path("transitions.draft.json")
    out.write_text(json.dumps(draft, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
