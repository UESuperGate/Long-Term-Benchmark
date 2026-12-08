#!/usr/bin/env python3
"""Author the canonical transition draft for Element X 02_global_search_history (v26.09.2 -> v26.10.0).

Expected values are derived by hand from the upstream v26.10.0 sources: GlobalSearchPresenter.kt (history mapping,
SaveQueryToHistory, SaveRoomToHistory, SearchHistoryResultSelected, RemoveSearchHistoryResult, ClearSearchHistory,
StartSearchBackfillWhenVisible, RoomListFilter.Joined), GlobalSearchView.kt (result and history clicks),
DefaultSearchHistoryStore.kt (dedupe, MAX_SEARCH_HISTORY_SIZE = 25, reset on unreadable file, delete on clear).
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

TASK = "02_global_search_history"
ROOMS = [
    {"roomId": "!atlas:example.org", "name": "Project Atlas", "membership": "JOINED"},
    {"roomId": "!budget:example.org", "name": "Budget 2027", "membership": "JOINED"},
    {"roomId": "!design:example.org", "name": "Design crit", "membership": "JOINED"},
    {"roomId": "!beacon:example.org", "name": "Project Beacon", "membership": "INVITED"},
    {"roomId": "!ops:example.org", "name": "Ops", "membership": "JOINED"},
]
NAMES = {r["roomId"]: r["name"] for r in ROOMS}
SEARCH = {"budget": {"endReached": True, "results": [
    {"eventId": "$m1", "roomId": "!budget:example.org", "senderId": "@ana:example.org", "body": "Budget draft attached"},
    {"eventId": "$m2", "roomId": "!left:example.org", "senderId": "@bo:example.org", "body": "old budget thread"}]}}


def q(term):
    return {"type": "query", "term": term}


def room(rid):
    return {"type": "room", "roomId": rid}


def item(entry):
    return ({"kind": "query", "term": entry["term"]} if entry["type"] == "query"
            else {"kind": "room", "roomId": entry["roomId"], "name": NAMES[entry["roomId"]]})


def given(history=None, flag=True, backfill_running=False):
    g = {"featureFlags": {"MessageSearch": flag}, "rooms": ROOMS, "messageSearch": SEARCH,
         "searchBackfill": {"alreadyRunning": backfill_running}}
    if history is not None:
        g["persistedSearchHistory"] = history
    return g


def ev(name, **fields):
    return {"name": name, **fields}


OPEN = ev("toggleSearchVisibility")
START = {"name": "startSearchBackfill", "strategy": "FOREGROUND"}
CLOSE = {"name": "closeSearchBackfill"}
EVIDENCE = {
    "androidProductionFinal": [
        "features/home/impl/src/main/kotlin/io/element/android/features/home/impl/search/GlobalSearchPresenter.kt",
        "features/home/impl/src/main/kotlin/io/element/android/features/home/impl/search/GlobalSearchView.kt",
        "features/home/impl/src/main/kotlin/io/element/android/features/home/impl/search/GlobalSearchState.kt",
        "features/home/impl/src/main/kotlin/io/element/android/features/home/impl/search/RoomListSearchDataSource.kt",
        "features/home/impl/src/main/kotlin/io/element/android/features/home/impl/search/history/DefaultSearchHistoryStore.kt",
        "features/home/impl/src/main/kotlin/io/element/android/features/home/impl/search/history/SearchHistoryStore.kt",
        "features/home/impl/src/main/kotlin/io/element/android/features/home/impl/search/history/DefaultSearchHistoryFileStore.kt",
    ],
    "upstreamCommits": ["8b1b5560d9", "6cde0706be", "3fe0e09e3c"],
}


def seq(*steps):
    return {"name": "searchSequence", "steps": list(steps)}


def case(n, key, area, g, event, state, effects=None, absent=(), invariants=()):
    if effects is None:
        # Opening search with message search enabled always starts the foreground backfill.
        enabled = g["featureFlags"]["MessageSearch"] and event == OPEN or (event.get("steps", [None])[0] == OPEN and g["featureFlags"]["MessageSearch"])
        effects = [START] if enabled else []
    expected = {"state": state, "effects": list(effects)}
    if absent:
        expected["absentEffects"] = list(absent)
    return {"traceSchemaVersion": 2, "caseId": f"gs_{n:03d}_{key}", "key": key, "functionalArea": area,
            "given": g, "event": event, "expected": expected,
            "invariants": list(invariants) or [f"{key} is observed through the production search owner after the real events"],
            "polarity": {"base": "semantic_fail", "final": "positive"}, "evidence": EVIDENCE}


def hist(*entries):
    return {"status": "success", "items": [item(e) for e in entries]}


QUERIES25 = [q(f"q{i:02d}") for i in range(1, 26)]
CASES = [
    case(1, "open_search_starts_foreground_backfill", "backfill", given(), OPEN,
         {"isSearchActive": True, "history": hist()}, effects=[START],
         invariants=["opening search with message search enabled starts one foreground search backfill"]),
    case(2, "completed_backfill_is_not_restarted", "backfill", given(),
         seq(OPEN, ev("sdkBackfillFinished"), ev("toggleSearchVisibility"), ev("toggleSearchVisibility")),
         {"isSearchActive": True}, effects=[START, CLOSE],
         invariants=["a completed backfill releases its handle", "reopening search after completion does not start another backfill"]),
    case(3, "closing_search_cancels_running_backfill", "backfill", given(),
         seq(OPEN, ev("toggleSearchVisibility"), ev("toggleSearchVisibility")),
         {"isSearchActive": True}, effects=[START, CLOSE, START],
         invariants=["closing search before completion closes the running backfill", "reopening restarts it"]),
    case(4, "backfill_start_failure_is_tolerated", "backfill_recovery", given(backfill_running=True),
         seq(OPEN, ev("toggleSearchVisibility"), ev("toggleSearchVisibility")),
         {"isSearchActive": True, "history": hist()}, effects=[START, START], absent=("closeSearchBackfill",),
         invariants=["a backfill that cannot start is not closed and is retried the next time search opens"]),
    case(5, "disabled_message_search_never_backfills", "backfill", given(history=[q("atlas")], flag=False), OPEN,
         {"isEnabled": False, "isSearchActive": True, "history": hist(q("atlas"))}, absent=("startSearchBackfill",),
         invariants=["no backfill runs while message search is disabled; recent searches still load"]),
    case(6, "room_search_lists_only_joined_rooms", "room_search", given(),
         seq(OPEN, ev("typeQuery", query="project")),
         {"query": "project", "target": "ROOMS", "results": {"status": "success", "type": "rooms", "roomIds": ["!atlas:example.org"]}},
         invariants=["rooms the user is only invited to are not global search results"]),
    case(7, "search_action_saves_query_first_and_persists", "history_save", given(history=[q("atlas"), room("!design:example.org")]),
         seq(OPEN, ev("typeQuery", query="budget"), ev("submitSearch")),
         {"history": hist(q("budget"), q("atlas"), room("!design:example.org")),
          "persistedHistory": [q("budget"), q("atlas"), room("!design:example.org")]},
         invariants=["the keyboard search action records the query as the most recent entry", "the history survives on disk"]),
    case(8, "blank_query_is_not_saved", "history_save", given(history=[q("atlas")]),
         seq(OPEN, ev("typeQuery", query="   "), ev("submitSearch")),
         {"history": hist(q("atlas")), "persistedHistory": [q("atlas")]},
         invariants=["a blank query is never recorded"]),
    case(9, "repeated_query_moves_to_front", "history_dedupe", given(history=[q("atlas"), q("budget"), q("crit")]),
         seq(OPEN, ev("typeQuery", query="crit"), ev("submitSearch")),
         {"history": hist(q("crit"), q("atlas"), q("budget")), "persistedHistory": [q("crit"), q("atlas"), q("budget")]},
         invariants=["an existing entry is moved to the front instead of being duplicated"]),
    case(10, "history_keeps_25_most_recent", "history_cap", given(history=QUERIES25),
         seq(OPEN, ev("typeQuery", query="fresh"), ev("submitSearch")),
         {"persistedHistory": [q("fresh")] + QUERIES25[:24]},
         invariants=["at most 25 entries are kept and the oldest is dropped"]),
    case(11, "unreadable_history_is_reset", "history_recovery", given(history="{not json"),
         seq(OPEN, ev("typeQuery", query="ops"), ev("submitSearch")),
         {"history": hist(q("ops")), "persistedHistory": [q("ops")]},
         invariants=["an unreadable history file is treated as empty and replaced on the next save"]),
    case(12, "unknown_room_entry_hidden_but_kept", "history_display",
         given(history=[room("!left:example.org"), q("atlas"), room("!design:example.org")]), OPEN,
         {"history": hist(q("atlas"), room("!design:example.org")),
          "persistedHistory": [room("!left:example.org"), q("atlas"), room("!design:example.org")]},
         invariants=["room entries for rooms the session no longer knows are not displayed", "they are not deleted from disk"]),
    case(13, "opening_message_result_saves_its_room", "history_save", given(history=[q("atlas")]),
         seq(OPEN, ev("typeQuery", query="budget"), ev("selectTarget", target="MESSAGES"),
             ev("openMessageResult", roomId="!budget:example.org", eventId="$m1")),
         {"target": "MESSAGES", "results": {"status": "success", "type": "messages", "eventIds": ["$m1"]},
          "history": hist(room("!budget:example.org"), q("atlas")),
          "persistedHistory": [room("!budget:example.org"), q("atlas")]},
         effects=[START, {"name": "navigateToRoom", "roomId": "!budget:example.org"}],
         invariants=["opening a search result navigates to it and records its room", "results in unknown rooms are dropped"]),
    case(14, "selecting_query_entry_searches_rooms", "history_select", given(history=[q("project"), q("atlas")]),
         seq(OPEN, ev("selectTarget", target="MESSAGES"), ev("selectHistoryItem", kind="query", term="project")),
         {"query": "project", "target": "ROOMS",
          "results": {"status": "success", "type": "rooms", "roomIds": ["!atlas:example.org"]},
          "history": hist(q("project"), q("atlas"))},
         effects=[START], absent=("navigateToRoom",),
         invariants=["a recent query is re-run against rooms", "selecting it does not reorder the history"]),
    case(15, "selecting_room_entry_reopens_room_first", "history_select", given(history=[q("atlas"), room("!design:example.org")]),
         seq(OPEN, ev("selectHistoryItem", kind="room", roomId="!design:example.org")),
         {"history": hist(room("!design:example.org"), q("atlas")),
          "persistedHistory": [room("!design:example.org"), q("atlas")]},
         effects=[START, {"name": "navigateToRoom", "roomId": "!design:example.org"}],
         invariants=["a recent room opens that room and becomes the most recent entry"]),
    case(16, "removing_entry_updates_list_and_disk", "history_remove",
         given(history=[q("atlas"), room("!design:example.org"), q("budget")]),
         seq(OPEN, ev("removeHistoryItem", kind="room", roomId="!design:example.org")),
         {"history": hist(q("atlas"), q("budget")), "persistedHistory": [q("atlas"), q("budget")]},
         invariants=["removing one entry keeps the others in order"]),
    case(17, "clearing_history_deletes_file", "history_clear", given(history=[q("atlas"), q("budget")]),
         seq(OPEN, ev("clearHistory")),
         {"history": hist(), "persistedHistory": None},
         invariants=["clearing empties the list and deletes the persisted file"]),
]

# Revision 2 (difficulty rebalance after DeepSeek 17/17 on both platforms): interactions between stated rules.
CASES += [
    case(18, "repeating_entry_in_full_history_drops_nothing", "history_cap", given(history=QUERIES25),
         seq(OPEN, ev("typeQuery", query="q25"), ev("submitSearch")),
         {"persistedHistory": [q("q25")] + QUERIES25[:24]},
         invariants=["moving an existing entry to the front of a full history keeps all 25 entries"]),
    case(19, "saving_after_clear_recreates_history", "history_clear", given(history=[q("atlas"), q("budget")]),
         seq(OPEN, ev("clearHistory"), ev("typeQuery", query="ops"), ev("submitSearch")),
         {"history": hist(q("ops")), "persistedHistory": [q("ops")]},
         invariants=["cleared entries do not come back when a new search is recorded"]),
    case(20, "query_recorded_exactly_as_typed", "history_save", given(history=[q("atlas")]),
         seq(OPEN, ev("typeQuery", query="  Atlas "), ev("submitSearch")),
         {"history": hist(q("  Atlas "), q("atlas")), "persistedHistory": [q("  Atlas "), q("atlas")]},
         invariants=["queries are not trimmed or case-folded, so differently typed queries are distinct entries"]),
    case(21, "reopening_search_resets_query_and_restarts_unfinished_backfill", "backfill", given(history=[q("atlas")]),
         seq(OPEN, ev("typeQuery", query="budget"), ev("submitSearch"), ev("toggleSearchVisibility"), ev("toggleSearchVisibility")),
         {"isSearchActive": True, "query": "", "results": {"status": "uninitialized"}, "history": hist(q("budget"), q("atlas"))},
         effects=[START, CLOSE, START],
         invariants=["closing search clears the query and results but not the history",
                     "a backfill that did not complete is started again on reopen"]),
    case(22, "room_entry_moves_front_when_reopened_from_results", "history_dedupe",
         given(history=[q("atlas"), room("!design:example.org"), q("budget")]),
         seq(OPEN, ev("typeQuery", query="design"), ev("openRoomResult", roomId="!design:example.org")),
         {"history": hist(room("!design:example.org"), q("atlas"), q("budget")),
          "persistedHistory": [room("!design:example.org"), q("atlas"), q("budget")]},
         effects=[START, {"name": "navigateToRoom", "roomId": "!design:example.org"}],
         invariants=["opening a room that is already in the history moves it to the front without duplicating it"]),
]


def main() -> int:
    draft = {"schemaVersion": 1, "taskId": TASK, "owner": "evaluator",
             "description": "Element X global search recent searches and search backfill, v26.09.2 -> v26.10.0", "cases": CASES}
    out = Path(sys.argv[1]) if len(sys.argv) > 1 else Path("transitions.draft.json")
    out.write_text(json.dumps(draft, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
