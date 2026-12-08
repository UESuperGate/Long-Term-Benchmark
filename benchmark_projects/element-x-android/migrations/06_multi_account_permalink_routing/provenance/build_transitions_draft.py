#!/usr/bin/env python3
"""Author the canonical transition draft for Element X 06_multi_account_permalink_routing (v26.10.1 -> v26.11.0).

Expected values are derived directly from upstream v26.11.0 (PR #7967, commit 94f4c1bc1e):
- appnav/intent/PermalinkSessionResolver.kt (DefaultPermalinkSessionResolver)
- appnav/RootFlowNode.kt (navigateTo, openPermalink, AccountSelect callback, attachPermalinkData)
- libraries/accountselect/api/AccountSelectEntryPoint.kt (Params)
- libraries/accountselect/impl/{AccountSelectPresenter,AccountSelectState,AccountSelectEvent,AccountSelectView,PermalinkDataPillText}.kt
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

TASK = "06_multi_account_permalink_routing"
A, B, C = "@alice:example.org", "@bob:example.org", "@carol:example.org"


def room(rid: str, name: str | None = None, membership: str = "JOINED", lookup_fails: bool = False):
    row = {
        "roomId": rid,
        "name": name or rid,
        "membership": membership,
        "lookupFails": lookup_fails,
    }
    return row


def session(
    uid: str,
    name: str | None = None,
    rooms: list | None = None,
    room_aliases: dict | None = None,
    dm_rooms: dict | None = None,
    valid: bool = True,
    restore_fails: bool = False,
    avatar_url: str | None = None,
    avatar_thumbnail: str | None = None,
    displayed_status: dict | None = None,
    unread_count: int = 0,
):
    row = {
        "userId": uid,
        "displayName": name,
        "isTokenValid": valid,
        "restoreFails": restore_fails,
        "unreadCount": unread_count,
        "rooms": [] if rooms is None else rooms,
        "roomAliases": {} if room_aliases is None else room_aliases,
        "dmRooms": {} if dm_rooms is None else dm_rooms,
    }
    if avatar_url is not None:
        row["avatarUrl"] = avatar_url
    if avatar_thumbnail is not None:
        row["avatarThumbnail"] = avatar_thumbnail
    if displayed_status is not None:
        row["displayedStatus"] = displayed_status
    return row


def given(sessions=None, latest=A):
    if sessions is None:
        sessions = [session(A, "Alice")]
    return {
        "latestSessionId": latest,
        "sessions": sessions,
    }


def ev(name: str, **fields):
    return {"name": name, **fields}


def seq(*steps):
    return {"name": "rootSequence", "steps": list(steps)}


START = ev("appStarted")


def user_status(emoji: str, text: str, kind: str = "UserSet"):
    return {"type": kind, "emoji": emoji, "text": text}


def nav_logged_in(sid: str):
    return {"target": "LoggedInFlow", "sessionId": sid}


def nav_account_select(sid: str):
    return {"target": "AccountSelect", "sessionId": sid}


def nav_room(sid: str, room_id_or_alias: str, via=(), event_id: str | None = None):
    row = {
        "target": "Room",
        "sessionId": sid,
        "roomIdOrAlias": room_id_or_alias,
        "viaParameters": list(via),
        "eventId": event_id,
    }
    return row


def nav_thread(sid: str, room_id_or_alias: str, thread_id: str, event_id: str | None = None):
    return {
        "target": "Thread",
        "sessionId": sid,
        "roomIdOrAlias": room_id_or_alias,
        "threadId": thread_id,
        "eventId": event_id,
    }


def nav_user(sid: str, user_id: str):
    return {
        "target": "UserProfile",
        "sessionId": sid,
        "userId": user_id,
    }


EVIDENCE = {
    "androidProductionFinal": [
        "appnav/src/main/kotlin/io/element/android/appnav/intent/PermalinkSessionResolver.kt",
        "appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt",
        "libraries/accountselect/api/src/main/kotlin/io/element/android/libraries/accountselect/api/AccountSelectEntryPoint.kt",
        "libraries/accountselect/impl/src/main/kotlin/io/element/android/libraries/accountselect/impl/AccountSelectEvent.kt",
        "libraries/accountselect/impl/src/main/kotlin/io/element/android/libraries/accountselect/impl/AccountSelectNode.kt",
        "libraries/accountselect/impl/src/main/kotlin/io/element/android/libraries/accountselect/impl/AccountSelectPresenter.kt",
        "libraries/accountselect/impl/src/main/kotlin/io/element/android/libraries/accountselect/impl/AccountSelectState.kt",
        "libraries/accountselect/impl/src/main/kotlin/io/element/android/libraries/accountselect/impl/AccountSelectView.kt",
        "libraries/accountselect/impl/src/main/kotlin/io/element/android/libraries/accountselect/impl/PermalinkDataPillText.kt",
    ],
    "upstreamTests": [
        "appnav/src/test/kotlin/io/element/android/appnav/intent/DefaultPermalinkSessionResolverTest.kt",
        "appnav/src/test/kotlin/io/element/android/appnav/RootFlowNodeTest.kt",
        "libraries/accountselect/impl/src/test/kotlin/io/element/android/libraries/accountselect/impl/AccountSelectPresenterTest.kt",
        "libraries/accountselect/impl/src/test/kotlin/io/element/android/libraries/accountselect/impl/PermalinkDataPillTextTest.kt",
    ],
    "upstreamCommits": [
        "94f4c1bc1e",
        "c9e77fc575",
        "fc8ad9896e",
        "c83c6be420",
        "112b427e4a",
        "de0a5b373d",
        "5a38f2ab1b",
        "14e2562a67",
    ],
}

CHECKPOINT_SPECS = [
    (
        "cp1_permalink_session_resolution",
        1,
        "Permalink session resolution across accounts",
        "Resolve room (!roomId, #alias:server, via params) and user (@user:server) permalinks across 0, 1, or multiple signed-in sessions directly to the single or most-recently-used joined session.",
    ),
    (
        "cp2_account_selection_sheet_and_pill",
        2,
        "Account selection sheet, permalink pill, and account rows",
        "Open AccountSelect when no account has joined the room or user DM, format PermalinkDataPillText for room/message/thread/user links, gate the room explanation banner, and render user status, unread indicator, and avatar.",
    ),
    (
        "cp3_session_switch_and_target_routing",
        3,
        "Account selection, session switching, and target routing",
        "Preview another account without prematurely collapsing the sheet or changing app session, confirm with active or switched account, complete session switch, route to room/thread/user target, and dismiss AccountSelect.",
    ),
    (
        "cp4_cancellation_errors_and_malformed_links",
        4,
        "Cancellation, malformed links, and lookup/switch recovery",
        "Dismiss AccountSelect without switching session, ignore malformed/unsupported matrix.to URIs, fall back to manual selection on hasJoined/DM lookup errors, and recover/retry after session-switch restoration failure.",
    ),
    (
        "cp5_multi_intent_session_lifecycle",
        5,
        "Multi-intent routing across membership and session lifecycle",
        "Handle sequential permalink intents across room join/leave membership updates, account sign-out shrinking sessions to 1, and pending permalink replacement.",
    ),
]


def case(n: int, cp_id: str, key: str, area: str, g: dict, event: dict, state: dict, effects=(), absent=(), invariants=()):
    expected = {"state": state, "effects": list(effects)}
    if absent:
        expected["absentEffects"] = list(absent)
    return {
        "traceSchemaVersion": 2,
        "caseId": f"mpr_{n:03d}_{key}",
        "key": key,
        "functionalArea": area,
        "checkpointId": cp_id,
        "given": g,
        "event": event,
        "expected": expected,
        "invariants": list(invariants) or [f"{key} matches v26.11.0 upstream behavior"],
        "polarity": {"base": "semantic_fail", "final": "positive"},
        "evidence": EVIDENCE,
    }


CP1 = "cp1_permalink_session_resolution"
CP2 = "cp2_account_selection_sheet_and_pill"
CP3 = "cp3_session_switch_and_target_routing"
CP4 = "cp4_cancellation_errors_and_malformed_links"
CP5 = "cp5_multi_intent_session_lifecycle"

CASES = [
    # --- cp1_permalink_session_resolution (6 cases) ---
    case(
        1, CP1,
        "room_id_permalink_routes_to_unique_joined_non_active_session",
        "permalink_session_resolution",
        given(sessions=[
            session(A, "Alice", rooms=[]),
            session(B, "Bob", rooms=[room("!r1:example.org", "General")]),
        ]),
        seq(START, ev("openPermalink", url="https://matrix.to/#/!r1:example.org?via=example.org")),
        {
            "latestSessionId": B,
            "backstack": [nav_logged_in(B), nav_room(B, "!r1:example.org", via=["example.org"])],
            "accountSelect": None,
        },
        invariants=[
            "when only a non-active session has joined !roomId, PermalinkSessionResolver resolves it and routes directly without AccountSelect",
            "via parameters are preserved on the attached Room navigation target",
        ],
    ),
    case(
        2, CP1,
        "room_alias_permalink_resolves_alias_and_via_params_to_joined_session",
        "permalink_session_resolution",
        given(sessions=[
            session(A, "Alice", rooms=[]),
            session(
                B,
                "Bob",
                rooms=[room("!eng:example.org", "Engineering")],
                room_aliases={"#eng:example.org": "!eng:example.org"},
            ),
        ]),
        seq(START, ev("openPermalink", url="https://matrix.to/#/%23eng:example.org?via=hs1.org&via=hs2.org")),
        {
            "latestSessionId": B,
            "backstack": [nav_logged_in(B), nav_room(B, "#eng:example.org", via=["hs1.org", "hs2.org"])],
            "accountSelect": None,
        },
        invariants=[
            "room alias permalinks resolve #alias:server across restored clients and match hasJoined against the resolved roomId",
        ],
    ),
    case(
        3, CP1,
        "room_permalink_both_joined_picks_most_recently_used_session",
        "permalink_session_resolution",
        given(
            sessions=[
                session(A, "Alice", rooms=[room("!r1:example.org", "General")]),
                session(B, "Bob", rooms=[room("!r1:example.org", "General")]),
                session(C, "Carol", rooms=[]),
            ],
            latest=B,
        ),
        seq(START, ev("openPermalink", url="https://matrix.to/#/!r1:example.org/$ev42")),
        {
            "latestSessionId": B,
            "backstack": [nav_logged_in(B), nav_room(B, "!r1:example.org", event_id="$ev42")],
            "accountSelect": None,
        },
        invariants=[
            "when multiple sessions have joined the room, PermalinkSessionResolver selects the most recently used joined session without AccountSelect",
        ],
    ),
    case(
        4, CP1,
        "user_permalink_routes_to_session_with_joined_dm_ignoring_invited_or_left",
        "permalink_session_resolution",
        given(sessions=[
            session(
                A, "Alice",
                rooms=[room("!dmA:example.org", membership="INVITED")],
                dm_rooms={"@dave:example.org": "!dmA:example.org"},
            ),
            session(
                B, "Bob",
                rooms=[room("!dmB:example.org", membership="LEFT")],
                dm_rooms={"@dave:example.org": "!dmB:example.org"},
            ),
            session(
                C, "Carol",
                rooms=[room("!dmC:example.org", membership="JOINED")],
                dm_rooms={"@dave:example.org": "!dmC:example.org"},
            ),
        ]),
        seq(START, ev("openPermalink", url="https://matrix.to/#/@dave:example.org")),
        {
            "latestSessionId": C,
            "backstack": [nav_logged_in(C), nav_user(C, "@dave:example.org")],
            "accountSelect": None,
        },
        invariants=[
            "resolveForUser checks findDM plus hasJoined so INVITED or LEFT DM rooms are skipped in favor of the JOINED DM session",
        ],
    ),
    case(
        5, CP1,
        "unauthenticated_zero_sessions_opens_login_then_multi_account_permalink_resolves",
        "permalink_session_resolution",
        given(sessions=[], latest=None),
        seq(
            START,
            ev("openPermalink", url="https://matrix.to/#/!r1:example.org"),
            ev("loginCompleted", userId=B, displayName="Bob", rooms=[room("!r1:example.org", "General")]),
            ev("openAddAccount"),
            ev("loginCompleted", userId=A, displayName="Alice", rooms=[]),
            ev("openPermalink", url="https://matrix.to/#/!r1:example.org"),
        ),
        {
            "latestSessionId": B,
            "backstack": [nav_logged_in(B), nav_room(B, "!r1:example.org")],
            "accountSelect": None,
        },
        invariants=[
            "with zero sessions, permalink handling opens NotLoggedInFlow; once signed in with multiple accounts, permalink routing resolves the joined session directly",
        ],
    ),
    case(
        6, CP1,
        "single_session_direct_route_with_via_then_multi_account_resolution",
        "permalink_session_resolution",
        given(sessions=[
            session(A, "Alice", rooms=[room("!r2:example.org", "News")]),
        ]),
        seq(
            START,
            ev("openPermalink", url="https://app.element.io/#/room/!r2:example.org?via=matrix.org"),
            ev("openAddAccount"),
            ev("loginCompleted", userId=B, displayName="Bob", rooms=[]),
            ev("openPermalink", url="https://app.element.io/#/room/!r2:example.org?via=matrix.org"),
        ),
        {
            "latestSessionId": A,
            "backstack": [nav_logged_in(A), nav_room(A, "!r2:example.org", via=["matrix.org"])],
            "accountSelect": None,
        },
        invariants=[
            "single-session permalinks route directly with via parameters; after adding a second unjoined session, the unique joined session is still selected directly",
        ],
    ),

    # --- cp2_account_selection_sheet_and_pill (6 cases) ---
    case(
        7, CP2,
        "unjoined_room_id_opens_account_select_with_pill_and_explanation",
        "account_selection_sheet",
        given(sessions=[
            session(A, "Alice", rooms=[room("!r1:example.org", membership="LEFT")]),
            session(B, "Bob", rooms=[room("!r1:example.org", membership="INVITED")]),
        ]),
        seq(START, ev("openPermalink", url="https://matrix.to/#/!r1:example.org")),
        {
            "latestSessionId": A,
            "backstack": [nav_logged_in(A), nav_account_select(A)],
            "accountSelect": {
                "linkPillText": "!r1:example.org",
                "isRoomLink": True,
                "showRoomSubtitle": True,
                "currentAccount": {"userId": A, "displayName": "Alice"},
                "otherAccounts": [{"user": {"userId": B, "displayName": "Bob"}, "unreadCount": 0}],
                "isAccountListExpanded": True,
                "continueEnabled": True,
            },
        },
        invariants=[
            "when no account has joined the room, AccountSelect opens with the room ID pill text, room explanation subtitle, and expanded account list",
        ],
    ),
    case(
        8, CP2,
        "message_event_permalink_formats_bubble_pill_with_alias",
        "permalink_pill_formatting",
        given(sessions=[session(A, "Alice"), session(B, "Bob")]),
        seq(START, ev("openPermalink", url="https://matrix.to/#/%23town:example.org/$msg99")),
        {
            "backstack": [nav_logged_in(A), nav_account_select(A)],
            "accountSelect": {
                "linkPillText": "💬 > #town:example.org",
                "isRoomLink": True,
                "showRoomSubtitle": True,
            },
        },
        invariants=[
            "room event permalinks format PermalinkDataPillText with the speech-bubble prefix followed by the room alias",
        ],
    ),
    case(
        9, CP2,
        "thread_permalink_formats_bubble_pill_with_room_id",
        "permalink_pill_formatting",
        given(sessions=[session(A, "Alice"), session(B, "Bob")]),
        seq(START, ev("openPermalink", url="https://matrix.to/#/!r3:example.org/$thread1/$reply2")),
        {
            "backstack": [nav_logged_in(A), nav_account_select(A)],
            "accountSelect": {
                "linkPillText": "💬 > !r3:example.org",
                "isRoomLink": True,
                "showRoomSubtitle": True,
            },
        },
        invariants=[
            "thread permalinks format PermalinkDataPillText with the speech-bubble prefix followed by the room ID",
        ],
    ),
    case(
        10, CP2,
        "user_permalink_without_dm_opens_account_select_omitting_room_explanation",
        "account_selection_sheet",
        given(sessions=[
            session(A, "Alice"),
            session(B, "Bob", rooms=[room("!dmB:example.org", membership="LEFT")], dm_rooms={"@eve:example.org": "!dmB:example.org"}),
        ]),
        seq(START, ev("openPermalink", url="https://app.element.io/#/user/@eve:example.org")),
        {
            "latestSessionId": A,
            "backstack": [nav_logged_in(A), nav_account_select(A)],
            "accountSelect": {
                "linkPillText": "@eve:example.org",
                "isRoomLink": False,
                "showRoomSubtitle": False,
                "currentAccount": {"userId": A},
                "otherAccounts": [{"user": {"userId": B}, "unreadCount": 0}],
            },
        },
        invariants=[
            "user permalinks without a joined DM open AccountSelect with userId pill text and omit the room-specific explanation subtitle",
        ],
    ),
    case(
        11, CP2,
        "account_select_renders_user_status_avatar_thumbnail_and_zero_unread",
        "account_selection_rows",
        given(sessions=[
            session(
                A, "Alice",
                avatar_url="mxc://alice",
                displayed_status=user_status("☕", "Coffee"),
                unread_count=4,
            ),
            session(
                B, "Bob",
                avatar_url="mxc://bob",
                avatar_thumbnail="thumb-bob",
                displayed_status=user_status("🌴", "Holiday"),
                unread_count=9,
            ),
            session(
                C, "Carol",
                restore_fails=True,
                displayed_status=user_status("💻", "Busy"),
                unread_count=3,
            ),
        ]),
        seq(START, ev("openPermalink", url="https://matrix.to/#/!unjoined:example.org")),
        {
            "accountSelect": {
                "currentAccount": {
                    "userId": A,
                    "displayName": "Alice",
                    "avatarUrl": "mxc://alice",
                    "displayedStatus": user_status("☕", "Coffee"),
                },
                "otherAccounts": [
                    {
                        "user": {
                            "userId": B,
                            "displayName": "Bob",
                            "avatarUrl": "mxc://bob",
                            "avatarThumbnail": "thumb-bob",
                            "displayedStatus": user_status("🌴", "Holiday"),
                        },
                        "unreadCount": 0,
                    },
                    {
                        "user": {
                            "userId": C,
                            "displayName": "Carol",
                            "avatarUrl": None,
                            "avatarThumbnail": None,
                            "displayedStatus": None,
                        },
                        "unreadCount": 0,
                    },
                ],
            },
        },
        invariants=[
            "AccountSelect displays avatarUrl, avatarThumbnail, and live displayedStatus for restored clients, null status for unrestored clients, and unreadCount 0",
        ],
    ),
    case(
        12, CP2,
        "account_select_updates_live_status_and_toggles_account_list",
        "account_selection_rows",
        given(sessions=[
            session(A, "Alice", displayed_status=user_status("🟢", "Online")),
            session(B, "Bob", displayed_status=user_status("🌙", "Away")),
        ]),
        seq(
            START,
            ev("openPermalink", url="https://matrix.to/#/!unjoined:example.org"),
            ev("sdkProfileChanged", sessionId=B, displayedStatus=user_status("🚀", "Focus")),
            ev("accountSelectToggleExpanded"),
        ),
        {
            "accountSelect": {
                "isAccountListExpanded": False,
                "otherAccounts": [
                    {
                        "user": {
                            "userId": B,
                            "displayedStatus": user_status("🚀", "Focus"),
                        },
                        "unreadCount": 0,
                    }
                ],
            },
        },
        invariants=[
            "AccountSelect observes live user status updates from in-memory clients and toggles the expandable account switch section",
        ],
    ),

    # --- cp3_session_switch_and_target_routing (5 cases) ---
    case(
        13, CP3,
        "preview_selecting_other_account_keeps_sheet_expanded_and_app_session_unchanged",
        "session_switch_and_routing",
        given(sessions=[session(A, "Alice"), session(B, "Bob")]),
        seq(
            START,
            ev("openPermalink", url="https://matrix.to/#/!r1:example.org"),
            ev("accountSelectSelectAccount", sessionId=B),
        ),
        {
            "latestSessionId": A,
            "backstack": [nav_logged_in(A), nav_account_select(A)],
            "accountSelect": {
                "currentAccount": {"userId": B},
                "otherAccounts": [{"user": {"userId": A}, "unreadCount": 0}],
                "isAccountListExpanded": True,
            },
        },
        invariants=[
            "selecting another account in AccountSelect updates only the sheet preview selection without collapsing the list or changing latestSessionId",
        ],
    ),
    case(
        14, CP3,
        "confirming_active_account_pops_sheet_and_opens_room",
        "session_switch_and_routing",
        given(sessions=[session(A, "Alice"), session(B, "Bob")]),
        seq(
            START,
            ev("openPermalink", url="https://matrix.to/#/!r1:example.org?via=s1"),
            ev("accountSelectConfirm"),
        ),
        {
            "latestSessionId": A,
            "backstack": [nav_logged_in(A), nav_room(A, "!r1:example.org", via=["s1"])],
            "accountSelect": None,
        },
        invariants=[
            "confirming the already-active account pops AccountSelect and attaches the room permalink target",
        ],
    ),
    case(
        15, CP3,
        "switching_to_inactive_account_completes_switch_and_opens_room",
        "session_switch_and_routing",
        given(sessions=[session(A, "Alice"), session(B, "Bob"), session(C, "Carol")]),
        seq(
            START,
            ev("openPermalink", url="https://matrix.to/#/%23club:example.org?via=matrix.org"),
            ev("accountSelectSelectAccount", sessionId=C),
            ev("accountSelectSelectAccount", sessionId=B),
            ev("accountSelectConfirm"),
        ),
        {
            "latestSessionId": B,
            "backstack": [nav_logged_in(B), nav_room(B, "#club:example.org", via=["matrix.org"])],
            "accountSelect": None,
        },
        invariants=[
            "confirming an inactive account switches the root session to that account, dismisses AccountSelect, and attaches the room target",
        ],
    ),
    case(
        16, CP3,
        "switching_account_routes_user_permalink_to_user_profile",
        "session_switch_and_routing",
        given(sessions=[session(A, "Alice"), session(B, "Bob"), session(C, "Carol")]),
        seq(
            START,
            ev("openPermalink", url="https://matrix.to/#/@zoe:example.org"),
            ev("accountSelectSelectAccount", sessionId=C),
            ev("accountSelectSelectAccount", sessionId=B),
            ev("accountSelectConfirm"),
        ),
        {
            "latestSessionId": B,
            "backstack": [nav_logged_in(B), nav_user(B, "@zoe:example.org")],
            "accountSelect": None,
        },
        invariants=[
            "confirming an inactive account for a user permalink switches session and navigates to UserProfile",
        ],
    ),
    case(
        17, CP3,
        "switching_account_routes_thread_permalink_with_focused_event",
        "session_switch_and_routing",
        given(sessions=[session(A, "Alice"), session(B, "Bob"), session(C, "Carol")]),
        seq(
            START,
            ev("openPermalink", url="https://matrix.to/#/!r9:example.org/$thread7/$reply8"),
            ev("accountSelectSelectAccount", sessionId=C),
            ev("accountSelectSelectAccount", sessionId=B),
            ev("accountSelectConfirm"),
        ),
        {
            "latestSessionId": B,
            "backstack": [
                nav_logged_in(B),
                nav_room(B, "!r9:example.org", event_id="$thread7"),
                nav_thread(B, "!r9:example.org", thread_id="$thread7", event_id="$reply8"),
            ],
            "accountSelect": None,
        },
        invariants=[
            "thread permalinks focus the thread root event in the room timeline and attach the Thread destination with the reply eventId",
        ],
    ),

    # --- cp4_cancellation_errors_and_malformed_links (6 cases) ---
    case(
        18, CP4,
        "dismissing_account_select_cancels_without_switching_session",
        "cancellation_and_errors",
        given(sessions=[session(A, "Alice"), session(B, "Bob")]),
        seq(
            START,
            ev("openPermalink", url="https://matrix.to/#/!r1:example.org"),
            ev("accountSelectSelectAccount", sessionId=B),
            ev("accountSelectDismiss"),
        ),
        {
            "latestSessionId": A,
            "backstack": [nav_logged_in(A)],
            "accountSelect": None,
        },
        invariants=[
            "dismissing AccountSelect after preview-selecting another account leaves latestSessionId unchanged and does not open the permalink",
        ],
    ),
    case(
        19, CP4,
        "malformed_and_unsupported_uris_are_ignored_preserving_state",
        "cancellation_and_errors",
        given(sessions=[session(A, "Alice"), session(B, "Bob")]),
        seq(
            START,
            ev("openPermalink", url="https://matrix.to/#/!unjoined:example.org"),
            ev("openPermalink", url="https://example.org/not-matrix"),
            ev("openPermalink", url="https://matrix.to/#/invalid_sigil"),
            ev("openPermalink", url="https://matrix.to/#/!invite:example.org?email=a@b.com&signurl=https://s&token=t"),
        ),
        {
            "latestSessionId": A,
            "backstack": [nav_logged_in(A), nav_account_select(A)],
            "accountSelect": {
                "linkPillText": "!unjoined:example.org",
                "isRoomLink": True,
                "showRoomSubtitle": True,
            },
        },
        invariants=[
            "FallbackLink and RoomEmailInviteLink URIs do not replace or disrupt an open AccountSelect flow",
        ],
    ),
    case(
        20, CP4,
        "has_joined_lookup_error_falls_back_to_account_select",
        "cancellation_and_errors",
        given(sessions=[
            session(A, "Alice", rooms=[room("!r1:example.org", lookup_fails=True)]),
            session(B, "Bob", rooms=[room("!r1:example.org", lookup_fails=True)]),
        ]),
        seq(START, ev("openPermalink", url="https://matrix.to/#/!r1:example.org")),
        {
            "latestSessionId": A,
            "backstack": [nav_logged_in(A), nav_account_select(A)],
            "accountSelect": {
                "linkPillText": "!r1:example.org",
                "isRoomLink": True,
                "showRoomSubtitle": True,
            },
        },
        invariants=[
            "errors during getRoomInfo/hasJoined lookups are absorbed per client and fall back cleanly to manual AccountSelect",
        ],
    ),
    case(
        21, CP4,
        "unrestorable_and_dm_error_sessions_skipped_for_healthy_joined_session",
        "cancellation_and_errors",
        given(sessions=[
            session(A, "Alice", dm_rooms={"@dave:example.org": {"roomId": None, "fails": True}}),
            session(B, "Bob", restore_fails=True, rooms=[room("!dmB:example.org")], dm_rooms={"@dave:example.org": "!dmB:example.org"}),
            session(C, "Carol", rooms=[room("!dmC:example.org")], dm_rooms={"@dave:example.org": "!dmC:example.org"}),
        ]),
        seq(START, ev("openPermalink", url="https://matrix.to/#/@dave:example.org")),
        {
            "latestSessionId": C,
            "backstack": [nav_logged_in(C), nav_user(C, "@dave:example.org")],
            "accountSelect": None,
        },
        invariants=[
            "sessions with failing findDM or failing getOrRestore are skipped by PermalinkSessionResolver without aborting resolution",
        ],
    ),
    case(
        22, CP4,
        "session_switch_restore_failure_keeps_account_select_and_preserves_session",
        "cancellation_and_errors",
        given(sessions=[
            session(A, "Alice"),
            session(B, "Bob", restore_fails=True),
        ]),
        seq(
            START,
            ev("openPermalink", url="https://matrix.to/#/!r1:example.org"),
            ev("accountSelectSelectAccount", sessionId=B),
            ev("accountSelectConfirm"),
        ),
        {
            "latestSessionId": A,
            "backstack": [nav_logged_in(A), nav_account_select(A)],
            "accountSelect": {
                "currentAccount": {"userId": B},
                "switchError": "SessionRestoreFailed",
            },
        },
        invariants=[
            "if restoring the chosen session fails on confirm, AccountSelect stays open with switchError and the active session is preserved",
        ],
    ),
    case(
        23, CP4,
        "retry_after_session_switch_failure_succeeds_and_clears_error",
        "cancellation_and_errors",
        given(sessions=[
            session(A, "Alice"),
            session(B, "Bob", restore_fails=True),
        ]),
        seq(
            START,
            ev("openPermalink", url="https://matrix.to/#/!r1:example.org"),
            ev("accountSelectSelectAccount", sessionId=B),
            ev("accountSelectConfirm"),
            ev("sessionRestoreStateChanged", sessionId=B, restoreFails=False),
            ev("accountSelectConfirm"),
        ),
        {
            "latestSessionId": B,
            "backstack": [nav_logged_in(B), nav_room(B, "!r1:example.org")],
            "accountSelect": None,
        },
        invariants=[
            "retrying accountSelectConfirm after the target session becomes restorable clears the switch error, switches session, and opens the room",
        ],
    ),

    # --- cp5_multi_intent_session_lifecycle (5 cases) ---
    case(
        24, CP5,
        "sequential_permalinks_reflect_room_join_and_leave_membership_updates",
        "multi_intent_lifecycle",
        given(sessions=[
            session(A, "Alice", rooms=[room("!r1:example.org", membership="JOINED")]),
            session(B, "Bob", rooms=[]),
        ]),
        seq(
            START,
            ev("openPermalink", url="https://matrix.to/#/!r1:example.org"),
            ev("roomMembershipChanged", sessionId=A, roomId="!r1:example.org", membership="LEFT"),
            ev("roomMembershipChanged", sessionId=B, roomId="!r1:example.org", membership="JOINED"),
            ev("openPermalink", url="https://matrix.to/#/!r1:example.org"),
        ),
        {
            "latestSessionId": B,
            "backstack": [nav_logged_in(B), nav_room(B, "!r1:example.org")],
            "accountSelect": None,
        },
        invariants=[
            "subsequent permalinks re-evaluate live hasJoined membership across sessions and switch to the newly joined account",
        ],
    ),
    case(
        25, CP5,
        "sequential_permalink_after_leaving_all_sessions_opens_account_select",
        "multi_intent_lifecycle",
        given(sessions=[
            session(A, "Alice", rooms=[room("!r1:example.org", membership="JOINED")]),
            session(B, "Bob", rooms=[]),
        ]),
        seq(
            START,
            ev("openPermalink", url="https://matrix.to/#/!r1:example.org"),
            ev("roomMembershipChanged", sessionId=A, roomId="!r1:example.org", membership="LEFT"),
            ev("openPermalink", url="https://matrix.to/#/!r1:example.org"),
        ),
        {
            "latestSessionId": A,
            "backstack": [
                nav_logged_in(A),
                nav_room(A, "!r1:example.org"),
                nav_account_select(A),
            ],
            "accountSelect": {
                "linkPillText": "!r1:example.org",
                "isRoomLink": True,
                "showRoomSubtitle": True,
            },
        },
        invariants=[
            "once the last joined session leaves a room, opening the permalink again falls back to AccountSelect",
        ],
    ),
    case(
        26, CP5,
        "sign_out_shrinking_sessions_to_one_routes_directly_without_sheet",
        "multi_intent_lifecycle",
        given(sessions=[
            session(A, "Alice", rooms=[]),
            session(B, "Bob", rooms=[room("!r1:example.org", membership="JOINED")]),
        ]),
        seq(
            START,
            ev("openPermalink", url="https://matrix.to/#/!r1:example.org"),
            ev("logoutSession", sessionId=B),
            ev("openPermalink", url="https://matrix.to/#/!r2:example.org"),
        ),
        {
            "latestSessionId": A,
            "sessions": [{"sessionId": A, "isTokenValid": True}],
            "cachedSessionIds": [A],
            "backstack": [nav_logged_in(A), nav_room(A, "!r2:example.org")],
            "accountSelect": None,
        },
        effects=[{"name": "logout", "sessionId": B}],
        invariants=[
            "after signing out one of two sessions, the remaining single session handles subsequent permalinks directly without AccountSelect even when unjoined",
        ],
    ),
    case(
        27, CP5,
        "pending_permalink_replaced_by_new_ambiguous_permalink",
        "multi_intent_lifecycle",
        given(sessions=[session(A, "Alice"), session(B, "Bob")]),
        seq(
            START,
            ev("openPermalink", url="https://matrix.to/#/!r1:example.org"),
            ev("openPermalink", url="https://matrix.to/#/@carol:example.org"),
        ),
        {
            "latestSessionId": A,
            "backstack": [nav_logged_in(A), nav_account_select(A)],
            "accountSelect": {
                "linkPillText": "@carol:example.org",
                "isRoomLink": False,
                "showRoomSubtitle": False,
            },
        },
        invariants=[
            "receiving a second ambiguous permalink while AccountSelect is open replaces the pending AccountSelect entry instead of stacking duplicates",
        ],
    ),
    case(
        28, CP5,
        "pending_permalink_replaced_by_unique_resolved_permalink_closes_sheet",
        "multi_intent_lifecycle",
        given(sessions=[
            session(A, "Alice", rooms=[]),
            session(B, "Bob", rooms=[room("!r2:example.org", membership="JOINED")]),
        ]),
        seq(
            START,
            ev("openPermalink", url="https://matrix.to/#/!r1:example.org"),
            ev("openPermalink", url="https://matrix.to/#/!r2:example.org"),
        ),
        {
            "latestSessionId": B,
            "backstack": [nav_logged_in(B), nav_room(B, "!r2:example.org")],
            "accountSelect": None,
        },
        invariants=[
            "receiving a resolvable permalink while AccountSelect is open replaces the pending selection and routes directly to the joined session",
        ],
    ),
]


def build_checkpoints(cases: list[dict]) -> list[dict]:
    by_cp: dict[str, list[str]] = {cp_id: [] for cp_id, _, _, _ in CHECKPOINT_SPECS}
    for c in cases:
        by_cp[c["checkpointId"]].append(c["caseId"])
    return [
        {
            "checkpointId": cp_id,
            "order": order,
            "title": title,
            "description": desc,
            "caseIds": by_cp[cp_id],
        }
        for cp_id, order, title, desc in CHECKPOINT_SPECS
    ]


def main() -> int:
    draft = {
        "schemaVersion": 1,
        "taskId": TASK,
        "owner": "evaluator",
        "description": "Element X multi-account permalink routing, v26.10.1 -> v26.11.0",
        "checkpoints": build_checkpoints(CASES),
        "cases": CASES,
    }
    out = Path(sys.argv[1]) if len(sys.argv) > 1 else Path("transitions.draft.json")
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps(draft, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
