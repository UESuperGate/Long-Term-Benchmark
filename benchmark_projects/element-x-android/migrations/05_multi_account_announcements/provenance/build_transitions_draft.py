#!/usr/bin/env python3
"""Author the canonical transition draft for Element X 05_multi_account_announcements (v26.09.4 -> v26.10.1).

Expected values are derived directly from the upstream v26.10.1 sources:
- PR #7865: Announcement.MultiAccount, DefaultAnnouncementService, DefaultAnnouncementStore,
  NotLoggedInFlowNode.onBuilt(), HomePresenter (showMultiAccountAnnouncement + auto-dismiss when >1 accounts),
  HomeView / MultiAccountAnnouncementBottomSheet
- PR #7904: Announcement.SwipeAvatarToSwitchAccount, RoomListPresenter (showSwipeAvatarBanner),
  RoomListBanner precedence, HomeTopBar (filter page != 1), HomeView / HomePresenter (DismissSwipeAvatarAnnouncement)
- PR #7917: RootFlowNode.navigateToSession (account switch handled at root instead of presenters)
- PR #7918: ConfirmAccountProviderNode/View back navigation when adding an account
- PR #7922 & #7961: PreferencesRootPresenter (OtherAccount with live displayedStatus, unreadCount, and fallback thumbnail)
- PR #7788: LogoutPresenter / LogoutState.currentUser (always open Logout screen from Settings, remove DirectLogout)
- PR #7899: ChooseSelfVerificationModePresenter / ChooseSelfVerificationModeState.currentUser
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

TASK = "05_multi_account_announcements"
A, B, C = "@alice:example.org", "@bob:example.org", "@carol:example.org"


def r(rid, name):
    return {"roomId": rid, "name": name}


A_ROOMS = [r("!a1:example.org", "General"), r("!a2:example.org", "Random")]
B_ROOMS = [r("!b1:example.org", "Beacon")]
C_ROOMS = [r("!c1:example.org", "Club")]


def session(
    uid,
    name,
    rooms=None,
    position=0,
    valid=True,
    restore_fails=False,
    avatar_url=None,
    avatar_thumbnail=None,
    unread_count=0,
    displayed_status=None,
    recovery_state="ENABLED",
    full_screen_banner=False,
    battery_banner=False,
    is_last_device=False,
    backup_steady=True,
):
    row = {
        "userId": uid,
        "displayName": name,
        "position": position,
        "isTokenValid": valid,
        "restoreFails": restore_fails,
        "unreadCount": unread_count,
        "recoveryState": recovery_state,
        "showFullScreenIntentBanner": full_screen_banner,
        "showBatteryOptimizationBanner": battery_banner,
        "isLastDevice": is_last_device,
        "isBackupUploadSteady": backup_steady,
        "rooms": A_ROOMS if rooms is None else rooms,
    }
    if avatar_url is not None:
        row["avatarUrl"] = avatar_url
    if avatar_thumbnail is not None:
        row["avatarThumbnail"] = avatar_thumbnail
    if displayed_status is not None:
        row["displayedStatus"] = displayed_status
    return row


def given(
    sessions=None,
    latest=A,
    multi_account=True,
    other_expanded=True,
    announcements=None,
):
    if sessions is None:
        sessions = [session(A, "Alice", A_ROOMS, position=0)]
    payload = {
        "latestSessionId": latest,
        "multiAccountEnabled": multi_account,
        "isOtherAccountsSectionExpanded": other_expanded,
        "sessions": sessions,
    }
    if announcements is not None:
        payload["announcements"] = announcements
    return payload


def ev(name, **fields):
    return {"name": name, **fields}


def seq(*steps):
    return {"name": "rootSequence", "steps": list(steps)}


START = ev("appStarted")


def target(kind, sid=None):
    row = {"target": kind}
    if sid is not None:
        row["sessionId"] = sid
    return row


def user_status(emoji, text, kind="UserSet"):
    return {"type": kind, "emoji": emoji, "text": text}


EVIDENCE = {
    "androidProductionFinal": [
        "features/announcement/api/src/main/kotlin/io/element/android/features/announcement/api/Announcement.kt",
        "features/announcement/impl/src/main/kotlin/io/element/android/features/announcement/impl/DefaultAnnouncementService.kt",
        "features/announcement/impl/src/main/kotlin/io/element/android/features/announcement/impl/store/DefaultAnnouncementStore.kt",
        "appnav/src/main/kotlin/io/element/android/appnav/NotLoggedInFlowNode.kt",
        "appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt",
        "features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomePresenter.kt",
        "features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeView.kt",
        "features/home/impl/src/main/kotlin/io/element/android/features/home/impl/components/HomeTopBar.kt",
        "features/home/impl/src/main/kotlin/io/element/android/features/home/impl/roomlist/RoomListPresenter.kt",
        "features/home/impl/src/main/kotlin/io/element/android/features/home/impl/roomlist/RoomListBanner.kt",
        "features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/root/PreferencesRootPresenter.kt",
        "features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/root/PreferencesRootNode.kt",
        "features/logout/impl/src/main/kotlin/io/element/android/features/logout/impl/LogoutPresenter.kt",
        "features/ftue/impl/src/main/kotlin/io/element/android/features/ftue/impl/sessionverification/choosemode/ChooseSelfVerificationModePresenter.kt",
        "features/login/impl/src/main/kotlin/io/element/android/features/login/impl/screens/confirmaccountprovider/ConfirmAccountProviderNode.kt",
    ],
    "upstreamCommits": [
        "9cb68844da",
        "0cf2eeb931",
        "0e6bc91e9d",
        "2a048a5ee5",
        "f62f5be16c",
        "d39249e241",
        "a2b2c2360a",
        "50aa723f63",
    ],
}


def case(n, key, area, g, event, state, effects=(), absent=(), invariants=()):
    expected = {"state": state, "effects": list(effects)}
    if absent:
        expected["absentEffects"] = list(absent)
    return {
        "traceSchemaVersion": 2,
        "caseId": f"maa_{n:03d}_{key}",
        "key": key,
        "functionalArea": area,
        "given": g,
        "event": event,
        "expected": expected,
        "invariants": list(invariants) or [f"{key} matches v26.10.1 upstream behavior"],
        "polarity": {"base": "semantic_fail", "final": "positive"},
        "evidence": EVIDENCE,
    }


TWO_SESSIONS = [
    session(A, "Alice", A_ROOMS, position=0),
    session(B, "Bob", B_ROOMS, position=1),
]

THREE_SESSIONS = [
    session(A, "Alice", A_ROOMS, position=0),
    session(B, "Bob", B_ROOMS, position=1),
    session(C, "Carol", C_ROOMS, position=2),
]


CASES = [
    # --- multi_account_announcement (PR #7865) ---
    case(
        1,
        "multi_account_announcement_shown_single_account",
        "multi_account_announcement",
        given(),
        START,
        {
            "announcementsToShow": ["MultiAccount", "SwipeAvatarToSwitchAccount"],
            "home": {"showMultiAccountAnnouncement": True},
            "roomList": {"showSwipeAvatarBanner": False, "banner": None},
        },
        invariants=[
            "with one account and MultiAccount enabled, the multi-account announcement sheet is shown",
            "the swipe avatar banner is not shown when only one account exists",
        ],
    ),
    case(
        2,
        "multi_account_announcement_hidden_when_flag_disabled",
        "multi_account_announcement",
        given(multi_account=False),
        START,
        {
            "announcementsToShow": ["MultiAccount", "SwipeAvatarToSwitchAccount"],
            "home": {"showMultiAccountAnnouncement": False},
        },
        invariants=[
            "MultiAccount remains pending in AnnouncementService when the MultiAccount flag is disabled, while Home hides the sheet",
        ],
    ),
    case(
        3,
        "dismiss_multi_account_announcement_persists_shown",
        "multi_account_announcement",
        given(),
        seq(START, ev("homeDismissMultiAccountAnnouncement")),
        {
            "announcementStatuses": {"MultiAccount": "Shown"},
            "announcementsToShow": ["SwipeAvatarToSwitchAccount"],
            "home": {"showMultiAccountAnnouncement": False},
        },
        invariants=[
            "dismissing the multi-account announcement persists Shown status and hides the bottom sheet",
        ],
    ),
    case(
        4,
        "multi_account_announcement_auto_dismissed_with_multiple_accounts",
        "multi_account_announcement",
        given(sessions=TWO_SESSIONS),
        START,
        {
            "announcementStatuses": {"MultiAccount": "Shown"},
            "home": {"showMultiAccountAnnouncement": False},
        },
        invariants=[
            "HomePresenter automatically marks MultiAccount as Shown when more than one session is stored",
        ],
    ),
    case(
        5,
        "multi_account_announcement_stays_dismissed_after_removing_account",
        "multi_account_announcement",
        given(sessions=TWO_SESSIONS),
        seq(START, ev("sessionRemoved", sessionId=B)),
        {
            "announcementStatuses": {"MultiAccount": "Shown"},
            "home": {"showMultiAccountAnnouncement": False},
        },
        invariants=[
            "once auto-dismissed by having multiple accounts, removing an account back to one does not re-show MultiAccount",
        ],
    ),
    case(
        6,
        "click_add_account_from_announcement_dismisses_and_opens_login",
        "multi_account_announcement",
        given(),
        seq(START, ev("homeClickAddAccountFromAnnouncement")),
        {
            "backstack": [target("LoggedInFlow", A), target("NotLoggedInFlow")],
            "announcementStatuses": {"MultiAccount": "Shown"},
            "home": {"showMultiAccountAnnouncement": False},
        },
        invariants=[
            "tapping Add account on the announcement sheet dismisses MultiAccount and opens NotLoggedInFlow",
        ],
    ),

    # --- login_onboarding (PR #7865 & #7918) ---
    case(
        7,
        "entering_login_flow_dismisses_multi_account_announcement",
        "login_onboarding",
        given(sessions=[], latest=None, multi_account=True),
        START,
        {
            "backstack": [target("NotLoggedInFlow")],
            "announcementStatuses": {"MultiAccount": "Shown"},
        },
        invariants=[
            "NotLoggedInFlow dismisses MultiAccount on entry when MultiAccount feature flag is enabled",
        ],
    ),
    case(
        8,
        "entering_login_flow_with_flag_off_keeps_multi_account_pending",
        "login_onboarding",
        given(sessions=[], latest=None, multi_account=False),
        START,
        {
            "backstack": [target("NotLoggedInFlow")],
            "announcementStatuses": {"MultiAccount": "NeverShown"},
            "announcementsToShow": ["MultiAccount", "SwipeAvatarToSwitchAccount"],
        },
        invariants=[
            "NotLoggedInFlow leaves MultiAccount as NeverShown when the MultiAccount feature flag is disabled",
        ],
    ),
    case(
        9,
        "adding_account_then_cancelling_back_returns_home_without_announcement",
        "login_onboarding",
        given(),
        seq(START, ev("openAddAccount"), ev("loginCancel")),
        {
            "backstack": [target("LoggedInFlow", A)],
            "announcementStatuses": {"MultiAccount": "Shown"},
            "home": {"showMultiAccountAnnouncement": False},
        },
        invariants=[
            "backing out of ConfirmAccountProvider returns from NotLoggedInFlow to Home, with MultiAccount already dismissed",
        ],
    ),

    # --- swipe_avatar_banner (PR #7904) ---
    case(
        10,
        "swipe_avatar_banner_shown_when_second_account_added",
        "swipe_avatar_banner",
        given(),
        seq(
            START,
            ev("openAddAccount"),
            ev("loginCompleted", userId=B, displayName="Bob", rooms=B_ROOMS),
        ),
        {
            "backstack": [target("LoggedInFlow", B)],
            "latestSessionId": B,
            "announcementStatuses": {
                "MultiAccount": "Shown",
                "SwipeAvatarToSwitchAccount": "NeverShown",
            },
            "roomList": {"showSwipeAvatarBanner": True, "banner": "SwipeAvatar"},
        },
        invariants=[
            "after adding a second account, SwipeAvatar banner is shown on the room list while SwipeAvatarToSwitchAccount is pending",
        ],
    ),
    case(
        11,
        "dismiss_swipe_avatar_banner_persists_shown",
        "swipe_avatar_banner",
        given(sessions=TWO_SESSIONS),
        seq(START, ev("homeDismissSwipeAvatarBanner")),
        {
            "announcementStatuses": {"SwipeAvatarToSwitchAccount": "Shown"},
            "roomList": {"showSwipeAvatarBanner": False, "banner": None},
        },
        invariants=[
            "closing the SwipeAvatarBanner persists SwipeAvatarToSwitchAccount as Shown and hides the banner",
        ],
    ),

    # --- room_list_banners (PR #7904) ---
    case(
        12,
        "swipe_avatar_banner_yields_to_higher_priority_banners",
        "room_list_banners",
        given(
            sessions=[
                session(
                    A,
                    "Alice",
                    A_ROOMS,
                    position=0,
                    recovery_state="DISABLED",
                    full_screen_banner=True,
                ),
                session(B, "Bob", B_ROOMS, position=1),
            ]
        ),
        seq(START, ev("roomListDismissBanner")),
        {
            "roomList": {
                "showSwipeAvatarBanner": True,
                "banner": "FullScreenIntentPermission",
            },
        },
        invariants=[
            "dismissing SetUpRecovery reveals FullScreenIntentPermission before SwipeAvatar according to RoomListBanner precedence",
        ],
    ),
    case(
        13,
        "swipe_avatar_banner_appears_after_higher_banners_dismissed",
        "room_list_banners",
        given(
            sessions=[
                session(
                    A,
                    "Alice",
                    A_ROOMS,
                    position=0,
                    recovery_state="DISABLED",
                    full_screen_banner=True,
                ),
                session(B, "Bob", B_ROOMS, position=1),
            ],
            announcements={"NewNotificationSound": "Show"},
        ),
        seq(
            START,
            ev("roomListDismissBanner"),
            ev("roomListDismissFullScreenIntentBanner"),
            ev("roomListDismissNewNotificationSoundBanner"),
        ),
        {
            "announcementStatuses": {
                "NewNotificationSound": "Shown",
                "SwipeAvatarToSwitchAccount": "NeverShown",
            },
            "roomList": {"showSwipeAvatarBanner": True, "banner": "SwipeAvatar"},
        },
        invariants=[
            "SwipeAvatar becomes the active RoomListBanner once security, full-screen-intent, and notification-sound banners are dismissed",
        ],
    ),
    case(
        14,
        "empty_room_list_hides_swipe_avatar_banner",
        "room_list_banners",
        given(
            sessions=[
                session(A, "Alice", [], position=0),
                session(B, "Bob", B_ROOMS, position=1),
            ]
        ),
        START,
        {
            "announcementStatuses": {"SwipeAvatarToSwitchAccount": "NeverShown"},
            "roomList": {
                "contentType": "Empty",
                "showSwipeAvatarBanner": False,
                "banner": None,
            },
        },
        invariants=[
            "an empty room list renders only security banners and never displays the SwipeAvatar banner",
        ],
    ),

    # --- home_account_switcher (PR #7904 & #7917) ---
    case(
        15,
        "swiping_avatar_to_neighbor_switches_account_and_dismisses_banner",
        "home_account_switcher",
        given(sessions=THREE_SESSIONS),
        seq(START, ev("homeSwipeAvatar", page=2)),
        {
            "backstack": [target("LoggedInFlow", B)],
            "latestSessionId": B,
            "announcementStatuses": {"SwipeAvatarToSwitchAccount": "Shown"},
            "home": {"currentUserAndNeighbors": [A, B, C]},
            "roomList": {"showSwipeAvatarBanner": False, "banner": None},
        },
        invariants=[
            "swiping the home avatar to page 2 switches to the next neighbor via RootFlow and dismisses SwipeAvatarToSwitchAccount",
        ],
    ),
    case(
        16,
        "settling_avatar_pager_on_current_page_keeps_account_and_banner",
        "home_account_switcher",
        given(sessions=TWO_SESSIONS),
        seq(START, ev("homeSwipeAvatar", page=1)),
        {
            "backstack": [target("LoggedInFlow", A)],
            "latestSessionId": A,
            "announcementStatuses": {"SwipeAvatarToSwitchAccount": "NeverShown"},
            "roomList": {"showSwipeAvatarBanner": True, "banner": "SwipeAvatar"},
        },
        invariants=[
            "HomeTopBar filters out settledPage == 1 so the current page never switches account or dismisses the swipe banner",
        ],
    ),
    case(
        17,
        "swiping_avatar_to_previous_neighbor_cycles_two_accounts",
        "home_account_switcher",
        given(sessions=TWO_SESSIONS),
        seq(START, ev("homeSwipeAvatar", page=0)),
        {
            "backstack": [target("LoggedInFlow", B)],
            "latestSessionId": B,
            "announcementStatuses": {"SwipeAvatarToSwitchAccount": "Shown"},
            "home": {"currentUserAndNeighbors": [A, B, A]},
        },
        invariants=[
            "with two accounts, swiping to page 0 switches to the other account and rebuilds the 3-item cyclic neighbor list",
        ],
    ),

    # --- preferences_other_accounts (PR #7917, #7922, #7961) ---
    case(
        18,
        "settings_renders_other_accounts_status_unread_and_thumbnail",
        "preferences_other_accounts",
        given(
            sessions=[
                session(A, "Alice", A_ROOMS, position=0),
                session(
                    B,
                    "Bob",
                    B_ROOMS,
                    position=1,
                    avatar_thumbnail="bob-thumb",
                    unread_count=7,
                    displayed_status=user_status("🌴", "Away"),
                ),
                session(
                    C,
                    "Carol",
                    C_ROOMS,
                    position=2,
                    restore_fails=True,
                    unread_count=4,
                    displayed_status=user_status("💻", "Busy"),
                ),
            ]
        ),
        seq(START, ev("openSettings")),
        {
            "backstack": [target("LoggedInFlow", A), target("Settings", A)],
            "preferences": {
                "isMultiAccountEnabled": True,
                "isOtherAccountsSectionExpanded": True,
                "otherSessions": [
                    {
                        "userId": B,
                        "displayName": "Bob",
                        "avatarThumbnail": "bob-thumb",
                        "displayedStatus": user_status("🌴", "Away"),
                        "unreadCount": 7,
                    },
                    {
                        "userId": C,
                        "displayName": "Carol",
                        "avatarThumbnail": None,
                        "displayedStatus": None,
                        "unreadCount": 0,
                    },
                ],
            },
        },
        invariants=[
            "Settings renders OtherAccount with stored avatarThumbnail plus live client status and unreadCount when restored, falling back to null status and 0 unread when client is absent",
        ],
    ),
    case(
        19,
        "settings_updates_other_account_status_and_unread_live",
        "preferences_other_accounts",
        given(
            sessions=[
                session(A, "Alice", A_ROOMS, position=0),
                session(B, "Bob", B_ROOMS, position=1, unread_count=2),
            ]
        ),
        seq(
            START,
            ev("openSettings"),
            ev(
                "sdkProfileChanged",
                sessionId=B,
                displayName="Bob from SDK",
                displayedStatus=user_status("🚀", "Focus"),
                unreadCount=12,
            ),
        ),
        {
            "preferences": {
                "otherSessions": [
                    {
                        "userId": B,
                        "displayName": "Bob",
                        "displayedStatus": user_status("🚀", "Focus"),
                        "unreadCount": 12,
                    }
                ]
            },
        },
        invariants=[
            "other account status and unreadCount update live from the SDK client while keeping stored displayName and avatarThumbnail",
        ],
    ),
    case(
        20,
        "settings_switch_session_routes_through_root_flow",
        "preferences_other_accounts",
        given(sessions=TWO_SESSIONS),
        seq(START, ev("openSettings"), ev("settingsSwitchToSession", sessionId=B)),
        {
            "backstack": [target("LoggedInFlow", B)],
            "latestSessionId": B,
            "announcementStatuses": {"SwipeAvatarToSwitchAccount": "NeverShown"},
            "roomList": {"showSwipeAvatarBanner": True, "banner": "SwipeAvatar"},
        },
        invariants=[
            "switching account from Settings routes through RootFlow.navigateToSession without dismissing SwipeAvatarToSwitchAccount",
        ],
    ),

    # --- logout_and_verification (PR #7788 & #7899) ---
    case(
        21,
        "settings_sign_out_always_opens_logout_screen_with_account_info",
        "logout_and_verification",
        given(
            sessions=[
                session(A, "Alice", A_ROOMS, position=0, is_last_device=False, backup_steady=True),
                session(B, "Bob", B_ROOMS, position=1),
            ]
        ),
        seq(START, ev("openSettings"), ev("settingsSignOutClick")),
        {
            "backstack": [
                target("LoggedInFlow", A),
                target("Settings", A),
                target("Logout", A),
            ],
            "sessions": [
                {"sessionId": A, "isTokenValid": True},
                {"sessionId": B, "isTokenValid": True},
            ],
            "logout": {
                "currentUser": {"userId": A, "displayName": "Alice"},
                "isLastDevice": False,
            },
        },
        absent=("logout",),
        invariants=[
            "Settings sign-out always opens the Logout screen showing currentUser info instead of performing direct sign-out",
        ],
    ),
    case(
        22,
        "logout_cancel_returns_to_settings_keeping_session",
        "logout_and_verification",
        given(
            sessions=[
                session(A, "Alice", A_ROOMS, position=0, is_last_device=False, backup_steady=True),
                session(B, "Bob", B_ROOMS, position=1),
            ]
        ),
        seq(START, ev("openSettings"), ev("settingsSignOutClick"), ev("logoutCancel")),
        {
            "backstack": [target("LoggedInFlow", A), target("Settings", A)],
            "sessions": [
                {"sessionId": A, "isTokenValid": True},
                {"sessionId": B, "isTokenValid": True},
            ],
            "logout": None,
        },
        absent=("logout",),
        invariants=[
            "cancelling on the Logout screen navigates back to Settings without signing out",
        ],
    ),
    case(
        23,
        "logout_confirm_removes_session_and_switches_to_remaining",
        "logout_and_verification",
        given(sessions=THREE_SESSIONS),
        seq(START, ev("openSettings"), ev("settingsSignOutClick"), ev("logoutConfirm")),
        {
            "backstack": [target("LoggedInFlow", B)],
            "latestSessionId": B,
            "sessions": [
                {"sessionId": B, "isTokenValid": True},
                {"sessionId": C, "isTokenValid": True},
            ],
            "cachedSessionIds": [B, C],
            "roomList": {"showSwipeAvatarBanner": True, "banner": "SwipeAvatar"},
        },
        effects=[{"name": "logout", "sessionId": A}],
        invariants=[
            "confirming logout emits logout for the active session, drops it from store and cache, and switches to the next latest session",
        ],
    ),
    case(
        24,
        "identity_confirmation_shows_current_user_info",
        "logout_and_verification",
        given(
            sessions=[
                session(A, "Alice", A_ROOMS, position=0, avatar_url="mxc://alice"),
                session(B, "Bob", B_ROOMS, position=1),
            ]
        ),
        seq(START, ev("openIdentityConfirmation")),
        {
            "backstack": [
                target("LoggedInFlow", A),
                target("IdentityConfirmation", A),
            ],
            "identityConfirmation": {
                "currentUser": {
                    "userId": A,
                    "displayName": "Alice",
                    "avatarUrl": "mxc://alice",
                }
            },
        },
        invariants=[
            "ChooseSelfVerificationModeState exposes currentUser with displayName and avatarUrl for the account being verified",
        ],
    ),
]


UI_ACTIONS = {
    "homeClickAddAccountFromAnnouncement": {"type": "click", "targetId": "home_announcement_add_account"},
    "homeDismissMultiAccountAnnouncement": {"type": "click", "targetId": "home_announcement_dismiss"},
    "homeDismissSwipeAvatarBanner": {"type": "click", "targetId": "home_dismiss_swipe_avatar_banner"},
    "homeSwipeAvatar": {"type": "click", "targetId": "home_avatar_page_{page}"},
    "openAddAccount": {"type": "click", "targetId": "home_open_add_account"},
    "openIdentityConfirmation": {"type": "click", "targetId": "home_open_identity_confirmation"},
    "openSettings": {"type": "click", "targetId": "home_open_settings"},
    "loginCancel": {"type": "click", "targetId": "login_cancel_btn"},
    "logoutConfirm": {"type": "click", "targetId": "logout_confirm_btn"},
    "logoutCancel": {"type": "click", "targetId": "logout_cancel_btn"},
    "roomListDismissBanner": {"type": "click", "targetId": "room_list_dismiss_banner"},
    "roomListDismissBatteryOptimizationBanner": {
        "type": "click",
        "targetId": "room_list_dismiss_battery_optimization_banner",
    },
    "roomListDismissFullScreenIntentBanner": {
        "type": "click",
        "targetId": "room_list_dismiss_full_screen_intent_banner",
    },
    "roomListDismissNewNotificationSoundBanner": {
        "type": "click",
        "targetId": "room_list_dismiss_new_notification_sound_banner",
    },
    "settingsSignOutClick": {"type": "click", "targetId": "settings_sign_out_btn"},
    "settingsSwitchToSession": {"type": "click", "targetId": "settings_account_row_{sessionId}"},
}


def main() -> int:
    draft = {
        "schemaVersion": 1,
        "taskId": TASK,
        "owner": "evaluator",
        "description": "Element X multi-account announcements, switcher, and account management, v26.09.4 -> v26.10.1",
        "uiInteractionMode": "real_ui",
        "uiActions": UI_ACTIONS,
        "cases": CASES,
    }
    out = Path(sys.argv[1]) if len(sys.argv) > 1 else Path("transitions.draft.json")
    out.write_text(json.dumps(draft, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
