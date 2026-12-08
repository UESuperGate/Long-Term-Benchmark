#!/usr/bin/env python3
"""Author the canonical transition draft for Element X 03_read_notification_cleanup (v26.09.4 -> v26.10.0).

Expected values are derived by hand from the upstream v26.10.0 sources: DefaultNotificationDrawerManager.kt
(clearReadRoomsNotifications, clearSummaryNotificationIfNeeded), NotificationCreator.kt (messageTag,
getMessageNotificationRoomId), LoggedInEventProcessor.kt (idempotent observeEvents, heartbeat cleanup,
stopObserving), HomePresenter.kt / HomeView.kt (totalUnreadCount and the Chats counter).
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

TASK = "03_read_notification_cleanup"
A, B, C, D, GONE = "!alpha:example.org", "!bravo:example.org", "!charlie:example.org", "!delta:example.org", "!gone:example.org"


def room(rid, name, notifications=0, messages=0, mentions=0):
    return {"roomId": rid, "name": name, "unread": {"notifications": notifications, "messages": messages, "mentions": mentions}}


ROOMS = [room(A, "Alpha"), room(B, "Bravo", notifications=2, messages=2), room(C, "Charlie", messages=1), room(D, "Delta", mentions=1)]


def msg(tag):
    return {"kind": "message", "tag": tag}


SUMMARY = {"kind": "summary"}
FALLBACK = {"kind": "fallback", "tag": "FALLBACK"}


def given(notifications=(), rooms=ROOMS, **extra):
    return {"sessionId": "@me:example.org", "rooms": rooms, "notifications": list(notifications), "totalUnreadCount": 0, **extra}


def ev(name, **fields):
    return {"name": name, **fields}


def seq(*steps):
    return {"name": "sessionSequence", "steps": list(steps)}


def shown(*items):
    return [{"kind": i["kind"], "tag": i.get("tag")} for i in items]


def cancel(item):
    return {"name": "cancelNotification", "kind": item["kind"], "tag": item.get("tag")}


CREATED, SYNC = ev("flowCreated"), ev("syncResponse")
EVIDENCE = {
    "androidProductionFinal": [
        "libraries/push/impl/src/main/kotlin/io/element/android/libraries/push/impl/notifications/DefaultNotificationDrawerManager.kt",
        "libraries/push/impl/src/main/kotlin/io/element/android/libraries/push/impl/notifications/factories/NotificationCreator.kt",
        "libraries/push/api/src/main/kotlin/io/element/android/libraries/push/api/notifications/NotificationCleaner.kt",
        "appnav/src/main/kotlin/io/element/android/appnav/LoggedInEventProcessor.kt",
        "appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt",
        "features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomePresenter.kt",
        "features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeView.kt",
    ],
    "upstreamCommits": ["b76548f9a2", "9cc5cf9a01", "9ac71fd35d"],
}


def case(n, key, area, g, event, state, effects=(), absent=(), invariants=()):
    expected = {"state": state, "effects": list(effects)}
    if absent:
        expected["absentEffects"] = list(absent)
    return {"traceSchemaVersion": 2, "caseId": f"rn_{n:03d}_{key}", "key": key, "functionalArea": area,
            "given": g, "event": event, "expected": expected,
            "invariants": list(invariants) or [f"{key} is observed through the production session owner after the real events"],
            "polarity": {"base": "semantic_fail", "final": "positive"}, "evidence": EVIDENCE}


ALL = [msg(A), msg(B), msg(C), msg(D), SUMMARY]
CASES = [
    case(1, "sync_dismisses_only_fully_read_rooms", "read_cleanup", given(ALL), seq(CREATED, SYNC),
         {"activeNotifications": shown(msg(B), msg(C), msg(D), SUMMARY)}, effects=[cancel(msg(A))],
         invariants=["a room notification is dismissed once the room has no unread notifications, messages or mentions",
                     "rooms with any unread count keep their notification"]),
    case(2, "last_dismissal_also_clears_summary", "summary", given([msg(A), SUMMARY]), seq(CREATED, SYNC),
         {"activeNotifications": []}, effects=[cancel(msg(A)), cancel(SUMMARY)],
         invariants=["the group summary is dismissed when it is the only notification left"]),
    case(3, "thread_notification_of_read_room_dismissed", "thread_tags",
         given([msg(f"{A}|$thread1"), msg(B), SUMMARY]), seq(CREATED, SYNC),
         {"activeNotifications": shown(msg(B), SUMMARY)}, effects=[cancel(msg(f"{A}|$thread1"))],
         invariants=["thread notification tags are mapped back to their room before checking read state"]),
    case(4, "unknown_room_and_fallback_notifications_kept", "read_cleanup",
         given([msg(GONE), FALLBACK, msg(A), SUMMARY]), seq(CREATED, SYNC),
         {"activeNotifications": shown(msg(GONE), FALLBACK, SUMMARY)}, effects=[cancel(msg(A))],
         invariants=["notifications of rooms the client cannot resolve, and non-room tags, are left alone"]),
    case(5, "room_read_on_later_sync_is_dismissed", "read_cleanup", given([msg(B), SUMMARY]),
         seq(CREATED, SYNC, ev("syncResponse", rooms=[room(B, "Bravo")])),
         {"activeNotifications": []}, effects=[cancel(msg(B)), cancel(SUMMARY)],
         invariants=["every sync heartbeat re-checks read state, so a room read on another device is dismissed on the next sync"]),
    case(6, "client_restore_failure_retried_next_sync", "read_cleanup_recovery",
         given([msg(A), SUMMARY], clientRestoreFailures=1), seq(CREATED, SYNC, SYNC),
         {"activeNotifications": []}, effects=[cancel(msg(A)), cancel(SUMMARY)],
         invariants=["if the session client cannot be restored nothing is dismissed and the next heartbeat tries again"]),
    case(7, "cleanup_runs_only_while_flow_observes", "lifecycle", given([msg(A), SUMMARY]),
         seq(SYNC, CREATED, ev("flowDestroyed"), SYNC, CREATED, SYNC),
         {"activeNotifications": []}, effects=[cancel(msg(A)), cancel(SUMMARY)],
         invariants=["heartbeats before creation or after destruction of the logged in flow do nothing", "observation restarts when the flow is created again"]),
    case(8, "repeated_creation_does_not_duplicate_snackbars", "lifecycle", given(),
         seq(CREATED, CREATED, ev("membershipChanged", roomId=A, isSpace=False, isUserInRoom=False, change="LEFT")),
         {}, effects=[{"name": "snackbar", "message": "common_current_user_left_room"}],
         invariants=["observing twice keeps a single observation"]),
    case(9, "destroy_stops_every_observation", "lifecycle", given([msg(A), SUMMARY]),
         seq(CREATED, CREATED, ev("flowDestroyed"), ev("membershipChanged", roomId=B, isSpace=False, isUserInRoom=False, change="LEFT"), SYNC),
         {"activeNotifications": shown(msg(A), SUMMARY)}, absent=("snackbar", "cancelNotification"),
         invariants=["stopping cancels all observation, including membership snackbars and heartbeat cleanup"]),
    case(10, "home_shows_total_unread_count", "home_unread", given(totalUnreadCount=7), CREATED,
         {"home": {"totalUnreadCount": 7, "chatsCounter": 7}},
         invariants=["the Chats navigation item shows the total unread count known by the client"]),
    case(11, "home_count_refreshes_and_hides_zero", "home_unread", given(totalUnreadCount=4),
         seq(CREATED, ev("syncResponse", totalUnreadCount=0)),
         {"home": {"totalUnreadCount": 0, "chatsCounter": None}},
         invariants=["the count is re-read after each sync heartbeat", "no counter is shown when nothing is unread"]),
    case(12, "home_count_failure_defaults_to_zero_then_recovers", "home_unread_recovery", given(totalUnreadCount="unavailable"),
         seq(CREATED, ev("syncResponse", totalUnreadCount=3)),
         {"home": {"totalUnreadCount": 3, "chatsCounter": 3}},
         invariants=["a failed unread count read is treated as zero and a later heartbeat recovers it"]),
]


def main() -> int:
    draft = {"schemaVersion": 1, "taskId": TASK, "owner": "evaluator",
             "description": "Element X cross-device read notification cleanup and home unread count, v26.09.4 -> v26.10.0", "cases": CASES}
    out = Path(sys.argv[1]) if len(sys.argv) > 1 else Path("transitions.draft.json")
    out.write_text(json.dumps(draft, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
