#!/usr/bin/env python3
"""Author the canonical transition draft for Element X 04_multi_account_share (v26.09.4 -> v26.10.1).

Expected values are derived by hand from the upstream v26.10.1 sources: RootFlowNode.kt (IncomingShare at the root,
setRoot keeping the share on top, attachSession on done, OtherAccountSessionVerification, observeRemovedSessions,
restoreAllSessions), RoomSelectPresenter.kt (accounts, invalid sessions, client restore errors, verification
navigation, SelectAccount), SharePresenter.kt / ShareEntryPoint.kt (session-aware share), RustMatrixClientFactory.kt
(one session delegate per client).
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

TASK = "04_multi_account_share"
A, B, C = "@alice:example.org", "@bob:example.org", "@carol:example.org"


def r(rid, name, membership="JOINED", is_space=False, send="ok"):
    return {"roomId": rid, "name": name, "membership": membership, "isSpace": is_space, "send": send}


A_ROOMS = [r("!a1:example.org", "Project Atlas"), r("!a2:example.org", "Family"), r("!a3:example.org", "Invites", membership="INVITED")]
B_ROOMS = [r("!b1:example.org", "Project Beacon"), r("!b2:example.org", "Ops", send="error"), r("!b3:example.org", "Team", is_space=True),
           r("!b4:example.org", "Design")]


def session(uid, name, rooms, valid=True, verification="Verified", restore_fails=False):
    return {"userId": uid, "displayName": name, "isTokenValid": valid, "verification": verification, "restoreFails": restore_fails, "rooms": rooms}


def given(b_verification="Verified", b_restore_fails=False, only_alice=False):
    sessions = [session(A, "Alice", A_ROOMS)]
    if not only_alice:
        sessions += [session(B, "Bob", B_ROOMS, verification=b_verification, restore_fails=b_restore_fails),
                     session(C, "Carol", [], valid=False)]
    return {"latestSessionId": A, "sessions": sessions}


def ev(name, **fields):
    return {"name": name, **fields}


def seq(*steps):
    return {"name": "rootSequence", "steps": list(steps)}


START, SHARE = ev("appStarted"), ev("incomingShare", text="hello from the gallery")
TEXT = "hello from the gallery"


def target(kind, sid=None, room=None):
    row = {"target": kind}
    if sid:
        row["sessionId"] = sid
    if room:
        row["roomId"] = room
    return row


def send(sid, room, result="ok"):
    return {"name": "send", "sessionId": sid, "roomId": room, "body": TEXT, "result": result}


def sessions_state(a=True, b=True, c=False):
    return [{"sessionId": A, "isTokenValid": a}, {"sessionId": B, "isTokenValid": b}, {"sessionId": C, "isTokenValid": c}]


EVIDENCE = {
    "androidProductionFinal": [
        "appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt",
        "appnav/src/main/kotlin/io/element/android/appnav/verification/OtherSessionVerificationNode.kt",
        "features/share/impl/src/main/kotlin/io/element/android/features/share/impl/SharePresenter.kt",
        "features/share/api/src/main/kotlin/io/element/android/features/share/api/ShareEntryPoint.kt",
        "libraries/roomselect/impl/src/main/kotlin/io/element/android/libraries/roomselect/impl/RoomSelectPresenter.kt",
        "libraries/roomselect/impl/src/main/kotlin/io/element/android/libraries/roomselect/impl/RoomSelectState.kt",
        "libraries/matrix/impl/src/main/kotlin/io/element/android/libraries/matrix/impl/RustMatrixClientFactory.kt",
    ],
    "upstreamCommits": ["80578d799f", "00dab131dd", "9bc7e751c4", "def8f7f348", "6c1cc4e3f7"],
}


def case(n, key, area, g, event, state, effects=(), absent=(), invariants=()):
    expected = {"state": state, "effects": list(effects)}
    if absent:
        expected["absentEffects"] = list(absent)
    return {"traceSchemaVersion": 2, "caseId": f"ma_{n:03d}_{key}", "key": key, "functionalArea": area,
            "given": g, "event": event, "expected": expected,
            "invariants": list(invariants) or [f"{key} is observed through the production application root after the real events"],
            "polarity": {"base": "semantic_fail", "final": "positive"}, "evidence": EVIDENCE}


CASES = [
    case(1, "startup_restores_every_valid_session", "session_restore", given(), START,
         {"backstack": [target("LoggedInFlow", A)], "cachedSessionIds": [A, B]},
         invariants=["every session with a valid token is restored at startup, not only the displayed one"]),
    case(2, "share_picker_offers_other_accounts", "account_switch", given(), seq(START, SHARE),
         {"backstack": [target("LoggedInFlow", A), target("IncomingShare", A)],
          "roomSelect": {"selectedAccount": A, "otherAccounts": [B, C], "showAccountSwitch": True, "isAccountListExpanded": False,
                         "hasRoomListError": False, "result": {"type": "Results", "roomIds": ["!a1:example.org", "!a2:example.org"]}}},
         invariants=["the share picker starts on the current account and offers every other stored account"]),
    case(3, "single_account_hides_account_switch", "account_switch", given(only_alice=True), seq(START, SHARE),
         {"roomSelect": {"selectedAccount": A, "otherAccounts": [], "showAccountSwitch": False}},
         invariants=["the account switch is hidden when there is no other account"]),
    case(4, "switching_account_resets_rooms_and_keeps_query", "account_switch", given(),
         seq(START, SHARE, ev("roomSelectSearch", query="project"), ev("roomSelectToggleRoom", roomId="!a1:example.org"),
             ev("roomSelectToggleAccountList"), ev("roomSelectSelectAccount", sessionId=B)),
         {"roomSelect": {"selectedAccount": B, "otherAccounts": [A, C], "selectedRoomIds": [], "query": "project",
                         "isAccountListExpanded": False, "hasRoomListError": False,
                         "result": {"type": "Results", "roomIds": ["!b1:example.org"]}}},
         invariants=["rooms picked for one account are dropped when switching account", "the query is kept and applied to the new account"]),
    case(5, "invalid_account_shows_error_without_restoring", "account_errors", given(),
         seq(START, SHARE, ev("roomSelectSelectAccount", sessionId=C)),
         {"cachedSessionIds": [A, B],
          "roomSelect": {"selectedAccount": C, "hasRoomListError": True, "selectedRoomIds": [], "result": {"type": "Initial"}}},
         invariants=["an account with an invalid token shows an error and is never restored"]),
    case(6, "unrestorable_account_shows_error", "account_errors", given(b_restore_fails=True),
         seq(START, SHARE, ev("roomSelectSelectAccount", sessionId=B)),
         {"cachedSessionIds": [A], "roomSelect": {"selectedAccount": B, "hasRoomListError": True, "result": {"type": "Initial"}}},
         invariants=["an account whose client cannot be restored shows an error instead of rooms"]),
    case(7, "unverified_account_requires_verification", "verification", given(b_verification="NotVerified"),
         seq(START, SHARE, ev("roomSelectSelectAccount", sessionId=B)),
         {"backstack": [target("LoggedInFlow", A), target("IncomingShare", A), target("OtherAccountSessionVerification", B)],
          "roomSelect": {"selectedAccount": B, "hasRoomListError": False}},
         invariants=["sharing with an unverified other account first opens its session verification"]),
    case(8, "verified_account_shares_and_becomes_current", "share_other_account", given(b_verification="NotVerified"),
         seq(START, SHARE, ev("roomSelectSelectAccount", sessionId=B), ev("sdkVerificationChanged", sessionId=B, status="Verified"),
             ev("verificationDone", sessionId=B), ev("roomSelectToggleRoom", roomId="!b1:example.org"), ev("roomSelectConfirm")),
         {"backstack": [target("LoggedInFlow", B), target("Room", B, "!b1:example.org")], "latestSessionId": B, "share": None},
         effects=[send(B, "!b1:example.org")],
         invariants=["after verification the share continues with that account", "sharing to one room switches to the sharing account and opens the room"]),
    case(9, "multi_room_share_switches_account_without_opening_room", "share_other_account", given(),
         seq(START, SHARE, ev("roomSelectSelectAccount", sessionId=B), ev("roomSelectToggleRoom", roomId="!b1:example.org"),
             ev("roomSelectToggleRoom", roomId="!b4:example.org"), ev("roomSelectConfirm")),
         {"backstack": [target("LoggedInFlow", B)], "latestSessionId": B, "share": None},
         effects=[send(B, "!b1:example.org"), send(B, "!b4:example.org")],
         invariants=["sharing to several rooms switches account without opening a room"]),
    case(10, "failed_share_keeps_picker_and_current_account", "share_failure", given(),
         seq(START, SHARE, ev("roomSelectSelectAccount", sessionId=B), ev("roomSelectToggleRoom", roomId="!b2:example.org"),
             ev("roomSelectConfirm")),
         {"backstack": [target("LoggedInFlow", A), target("IncomingShare", A)], "latestSessionId": A, "share": {"status": "failure"}},
         effects=[send(B, "!b2:example.org", "error")],
         invariants=["a failed send keeps the share screen and does not switch account"]),
    case(11, "signing_out_current_account_keeps_share_on_top", "signed_out", given(),
         seq(START, SHARE, ev("roomSelectToggleRoom", roomId="!a1:example.org"), ev("sdkAuthError", sessionId=A)),
         {"backstack": [target("SignedOutFlow", A), target("IncomingShare", A)], "sessions": sessions_state(a=False),
          "roomSelect": {"selectedAccount": A, "hasRoomListError": True, "selectedRoomIds": []}},
         invariants=["the signed out screen replaces the root under the share, which stays displayed",
                     "rooms picked for the signed out account are dropped"]),
    case(12, "share_finished_with_other_account_after_sign_out", "signed_out", given(),
         seq(START, SHARE, ev("sdkAuthError", sessionId=A), ev("roomSelectSelectAccount", sessionId=B),
             ev("roomSelectToggleRoom", roomId="!b1:example.org"), ev("roomSelectConfirm")),
         {"backstack": [target("LoggedInFlow", B), target("Room", B, "!b1:example.org")], "latestSessionId": B},
         effects=[send(B, "!b1:example.org")],
         invariants=["after the current account is signed out the share can still be completed with another account"]),
    case(13, "auth_error_invalidates_only_the_failing_client", "session_delegate", given(),
         seq(START, ev("sdkAuthError", sessionId=A)),
         {"backstack": [target("SignedOutFlow", A)], "sessions": sessions_state(a=False), "cachedSessionIds": [A, B]},
         invariants=["with several restored clients, an auth error marks only the session of the client that received it"]),
    case(14, "auth_error_on_other_account_keeps_current_session", "session_delegate", given(),
         seq(START, ev("sdkAuthError", sessionId=B)),
         {"backstack": [target("LoggedInFlow", A)], "sessions": sessions_state(b=False)},
         invariants=["an auth error of another account does not sign out the displayed one"]),
    case(15, "removed_account_drops_its_verification_screen", "verification_recovery", given(b_verification="NotVerified"),
         seq(START, SHARE, ev("roomSelectSelectAccount", sessionId=B), ev("sessionRemoved", sessionId=B)),
         {"backstack": [target("LoggedInFlow", A), target("IncomingShare", A)], "cachedSessionIds": [A],
          "roomSelect": {"selectedAccount": B, "otherAccounts": [A, C], "hasRoomListError": True}},
         invariants=["the verification of a session removed from the store cannot continue and is closed",
                     "its client is dropped from the cache and the picker reports the account as unusable"]),
    case(16, "cancelling_share_removes_overlay_without_sending", "share_cancel", given(),
         seq(START, SHARE, ev("roomSelectToggleRoom", roomId="!a1:example.org"), ev("roomSelectCancel")),
         {"backstack": [target("LoggedInFlow", A)], "latestSessionId": A, "cachedSessionIds": [A, B],
          "share": None, "roomSelect": None},
         absent=("send",),
         invariants=["cancelling an incoming share dismisses the share screen without sending or dropping restored sessions"]),
    case(17, "sharing_with_displayed_account_to_two_rooms_keeps_home", "share_same_account", given(),
         seq(START, SHARE, ev("roomSelectToggleRoom", roomId="!a1:example.org"),
             ev("roomSelectToggleRoom", roomId="!a2:example.org"), ev("roomSelectConfirm")),
         {"backstack": [target("LoggedInFlow", A)], "latestSessionId": A, "cachedSessionIds": [A, B], "share": None},
         effects=[send(A, "!a1:example.org"), send(A, "!a2:example.org")],
         invariants=["sharing with the displayed account to several rooms sends with its client and returns to home"]),
    case(18, "auth_error_on_selected_other_account_clears_picked_rooms", "account_errors", given(),
         seq(START, SHARE, ev("roomSelectSelectAccount", sessionId=B),
             ev("roomSelectToggleRoom", roomId="!b1:example.org"), ev("sdkAuthError", sessionId=B)),
         {"backstack": [target("LoggedInFlow", A), target("IncomingShare", A)], "sessions": sessions_state(b=False),
          "roomSelect": {"selectedAccount": B, "selectedRoomIds": [], "hasRoomListError": True, "result": {"type": "Initial"}}},
         invariants=["when the selected other account loses auth mid-share, its picked rooms are cleared and an error is shown",
                     "the displayed account underneath remains signed in"]),
    case(19, "retrying_share_after_clearing_failure_succeeds", "share_failure", given(),
         seq(START, SHARE, ev("roomSelectSelectAccount", sessionId=B),
             ev("roomSelectToggleRoom", roomId="!b1:example.org"), ev("roomSelectToggleRoom", roomId="!b2:example.org"),
             ev("roomSelectConfirm"), ev("shareClearError"),
             ev("roomSelectToggleRoom", roomId="!b2:example.org"), ev("roomSelectConfirm")),
         {"backstack": [target("LoggedInFlow", B), target("Room", B, "!b1:example.org")], "latestSessionId": B, "share": None},
         effects=[send(B, "!b1:example.org"), send(B, "!b2:example.org", "error"), send(B, "!b1:example.org")],
         invariants=["after dismissing a share failure and removing the failing room, retrying completes and switches account"]),
    case(20, "search_on_switched_account_excludes_spaces_and_reports_empty", "account_switch", given(),
         seq(START, SHARE, ev("roomSelectSelectAccount", sessionId=B), ev("roomSelectSearch", query="Team")),
         {"roomSelect": {"selectedAccount": B, "query": "Team", "hasRoomListError": False,
                         "result": {"type": "NoResultsFound"}}},
         invariants=["spaces are excluded from search results on switched accounts, producing no results when only a space matches"]),
    case(21, "auth_error_while_displayed_then_cancel_shows_signed_out", "signed_out", given(),
         seq(START, SHARE, ev("sdkAuthError", sessionId=A), ev("roomSelectCancel")),
         {"backstack": [target("SignedOutFlow", A)], "sessions": sessions_state(a=False), "share": None, "roomSelect": None},
         absent=("send",),
         invariants=["cancelling a share after the displayed session was signed out reveals the signed out root underneath"]),
    case(22, "removing_unselected_account_drops_client_and_keeps_picked_rooms", "session_delegate", given(),
         seq(START, SHARE, ev("roomSelectToggleRoom", roomId="!a1:example.org"), ev("sessionRemoved", sessionId=B)),
         {"backstack": [target("LoggedInFlow", A), target("IncomingShare", A)], "cachedSessionIds": [A],
          "roomSelect": {"selectedAccount": A, "otherAccounts": [C], "selectedRoomIds": ["!a1:example.org"],
                         "hasRoomListError": False}},
         invariants=["removing an unselected session drops only its client from cache without disturbing picked rooms"]),
]


def main() -> int:
    draft = {"schemaVersion": 1, "taskId": TASK, "owner": "evaluator",
             "description": "Element X share to any signed-in account, v26.09.4 -> v26.10.1", "cases": CASES}
    out = Path(sys.argv[1]) if len(sys.argv) > 1 else Path("transitions.draft.json")
    out.write_text(json.dumps(draft, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
