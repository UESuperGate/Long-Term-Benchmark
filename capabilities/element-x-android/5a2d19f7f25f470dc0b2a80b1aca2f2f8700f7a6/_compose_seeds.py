#!/usr/bin/env python3
"""Compose regenerable Element X SPEC-01 seed JSON files (evidence + remaining).

Run from repo or any cwd:
  python capabilities/element-x-android/5a2d19f7…/_compose_seeds.py

Writes:
  _seed/evidence-batch-20261214.json
  _seed/remaining-batch-20261214.json
"""
from __future__ import annotations

import json
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
COV = json.loads(
    (ROOT / "clients/element-x-android/provenance/coverage.json").read_text(encoding="utf-8")
)
INV = json.loads(
    (
        ROOT
        / "audits/full_client_inventory_20261210/element-x-android/v0.5.0/inventory.json"
    ).read_text(encoding="utf-8")
)

AUD = "audits/native_dependency_migration_20261210"
H_CODE = [
    "clients/element-x-android/harmony/entry/src/main/ets/pages/Index.ets",
    "clients/element-x-android/harmony/entry/src/main/ets/platform/MatrixClient.ets",
]
H_BRIDGE = H_CODE + [
    "clients/element-x-android/harmony/entry/src/main/cpp/matrix_bridge.cpp",
]

COMMON = {
    "schemaVersion": 1,
    "projectId": "element-x-android",
    "androidRef": "v0.5.0",
    "androidCommit": "5a2d19f7f25f470dc0b2a80b1aca2f2f8700f7a6",
    "androidTree": "c42f2eca6eed30584ef9a90a9ecdf2261ad1cb65",
    "androidVariant": "gplayDebug",
    "agentResult": False,
    "taskBindingsChanged": False,
    "reviewDate": "2026-12-14",
    "commonSrc01": {
        "androidVariant": "gplayDebug",
        "productFlavorsKnown": ["gplay", "fdroid", "enterprise"],
        "buildTypesKnown": ["debug", "release", "nightly"],
        "appModuleSourceSetsKnown": ["main", "gplay", "fdroid", "enterprise", "debug", "release"],
        "sourceSetsNote": (
            "Inventory lists multi-module Element X sources under features/* and libraries/*. "
            "Locked shared-client Android variant is gplayDebug. Enterprise submodule exists as "
            "gitlink; full Gradle resolution, merged manifest, generated code, and transitive ABI "
            "closure are NOT claimed."
        ),
        "baselinePath": "_sources/elementx-baseline-v050",
        "inventoryPath": "audits/full_client_inventory_20261210/element-x-android/v0.5.0/inventory.json",
        "knownFlagsDiscoverable": [
            "gplayDebug is the locked shared-client Android variant in clients/element-x-android/provenance/coverage.json.",
            "Matrix Android SDK 0.2.34 pinned; OHOS libmatrixclient.so rebuilt in elementx-rebuild-formal-v1.",
            "Private Dendrite + sliding-sync used for dual/native regressions when cited.",
        ],
        "dependencyClosureClaimed": False,
    },
}


def beh(
    id_: str,
    entry: str,
    preconditions: list,
    actions: list,
    android_expected: str,
    observable: list,
    *,
    allowed: list | None = None,
    failure: list | None = None,
    harmony: list | None = None,
) -> dict:
    return {
        "id": id_,
        "entry": entry,
        "preconditions": preconditions,
        "actions": actions,
        "androidExpected": android_expected,
        "observable": observable,
        "allowedSystemDelta": allowed or [],
        "failureBranches": failure or [],
        "harmonyCode": harmony if harmony is not None else ["pages/Index.ets", "platform/MatrixClient.ets"],
    }


def ev(
    behavior_id: str,
    scenario_id: str,
    status: str,
    *,
    android: list | None = None,
    harmony: list | None = None,
    summary: str,
    limitation: str | None = None,
    blocker: str | None = None,
) -> dict:
    row = {
        "behaviorId": behavior_id,
        "scenarioId": scenario_id,
        "status": status,
        "androidReports": android or [],
        "harmonyReports": harmony or [],
        "summary": summary,
        "limitation": limitation,
    }
    if blocker:
        row["blocker"] = blocker
    return row


def domain(
    group: str,
    rationale: str,
    entry_ids: list,
    symbols: list,
    behaviors: list,
    evidence: list,
    harmony_code: list | None = None,
) -> dict:
    return {
        "group": group,
        "inclusionRationale": rationale,
        "entryIds": entry_ids,
        "androidSymbols": symbols,
        "harmonyProductionCode": harmony_code or H_CODE,
        "behaviors": behaviors,
        "evidence": evidence,
    }


def evidence_domains() -> dict:
    d: dict[str, dict] = {}

    # --- login / account ---
    d["features/login"] = domain(
        "login_account",
        "First-version login UI; password homeserver login + session restore against private Dendrite.",
        ["login.provider", "login.password", "login.session-restore"],
        ["AttemptLogin", "AccountProvider", "DefaultLoginPresenter", "LoginNode"],
        [
            beh(
                "login.password.success",
                "login.password",
                ["anonymous", "private Dendrite reachable", "valid test account"],
                ["select custom provider / homeserver", "enter user/password", "submit"],
                "Password login succeeds; authenticated Chats / room list reachable.",
                ["authenticated chrome", "userId visible or rooms load"],
                failure=["wrong password rejected", "homeserver unreachable"],
            ),
            beh(
                "login.password.reject-wrong",
                "login.password",
                ["anonymous", "private Dendrite reachable"],
                ["submit wrong password"],
                "Login fails; remains anonymous with error.",
                ["error notice", "still anonymous"],
                failure=["false success"],
            ),
            beh(
                "login.session.cold-restore",
                "login.session-restore",
                ["prior successful password login with encrypted session store"],
                ["kill process", "cold start"],
                "Encrypted session restored without re-prompt when keys present.",
                ["authenticated after cold start"],
                failure=["missing DB key fails closed without inventing keys"],
            ),
            beh(
                "login.oidc.browser-flow",
                "login.provider",
                ["OIDC-capable homeserver"],
                ["start OIDC browser login", "complete redirect"],
                "OIDC login completes per upstream Element X.",
                ["authenticated via OIDC"],
                failure=["cancel", "redirect failure"],
                harmony=[],
            ),
        ],
        [
            ev(
                "login.password.success",
                "account-password-login",
                "dual_pass",
                android=[f"{AUD}/elementx-android-account-v5/report.json"],
                harmony=[f"{AUD}/elementx-account-rooms-v2/report.json"],
                summary="Harmony account-rooms-v2 password login PASS; Android account-v5 initial sync/login PASS on same private Dendrite lineage.",
                limitation="Android account-v6 later probe failed; cite v5 as the verified Android login evidence.",
            ),
            ev(
                "login.password.reject-wrong",
                "account-wrong-password",
                "harmony_only",
                harmony=[f"{AUD}/elementx-account-rooms-v2/report.json"],
                summary="Harmony account-rooms-v2 records wrong-password rejection; no dedicated Android dual report for reject path.",
            ),
            ev(
                "login.session.cold-restore",
                "account-cold-session",
                "dual_pass",
                android=[f"{AUD}/elementx-android-account-v5/report.json"],
                harmony=[f"{AUD}/elementx-account-rooms-v2/report.json"],
                summary="Both sides restore encrypted session after cold start (Harmony Asset+SQLite; Android account-v5).",
            ),
            ev(
                "login.oidc.browser-flow",
                "oidc-browser",
                "unverified",
                summary="OIDC browser login/logout not dual-verified for v0.5.0 shared client.",
            ),
        ],
        H_BRIDGE,
    )

    d["features/logout"] = domain(
        "login_account",
        "Direct logout clears durable session; cold start must remain anonymous.",
        ["settings.logout", "logout.confirm"],
        ["DefaultDirectLogoutPresenter", "DefaultLogoutEntryPoint", "DirectLogoutView"],
        [
            beh(
                "logout.session.clear-persist",
                "settings.logout",
                ["authenticated session"],
                ["logout", "cold start"],
                "Session/store cleared; restart anonymous.",
                ["anonymous chrome after restart"],
                failure=["partial clear leaving sync"],
            ),
            beh(
                "logout.oidc.browser-end",
                "settings.logout",
                ["OIDC session with end-session endpoint"],
                ["logout triggering browser end-session"],
                "OIDC browser logout completes when upstream requires it.",
                ["browser end-session observed or documented skip"],
                harmony=[],
            ),
        ],
        [
            ev(
                "logout.session.clear-persist",
                "logout-cold-anonymous",
                "dual_pass",
                android=[f"{AUD}/elementx-android-chat-v13/report.json"],
                harmony=[
                    f"{AUD}/elementx-timeline-native-v17/report.json",
                    f"{AUD}/elementx-account-rooms-v2/report.json",
                ],
                summary="Harmony timeline-v17/account-rooms-v2 logoutPersisted; Android chat-v13 includes logout/cross-account paths in dual timeline lineage.",
                limitation="OIDC browser end-session still open.",
            ),
            ev(
                "logout.oidc.browser-end",
                "oidc-logout",
                "unverified",
                summary="OIDC browser logout not verified; password-session logout only.",
            ),
        ],
    )

    d["features/signedout"] = domain(
        "login_account",
        "Signed-out / soft-logout UX after server invalidates session.",
        ["signedout.screen", "signedout.sign-in-again"],
        ["SignedOutEntryPoint", "SignInAgain", "DefaultSignedOutEntryPoint"],
        [
            beh(
                "signedout.soft-logout.reauth",
                "signedout.screen",
                ["session soft-logged-out by server"],
                ["observe signed-out screen", "sign in again"],
                "User can re-authenticate without silent wrong-account resume.",
                ["signed-out chrome", "reauth path"],
            ),
        ],
        [
            ev(
                "signedout.soft-logout.reauth",
                "soft-logout",
                "unverified",
                summary="No dedicated soft-logout dual report for v0.5.0; password logout covered under features/logout.",
            ),
        ],
    )

    d["features/ftue"] = domain(
        "login_account",
        "First-time user experience including analytics opt-in and recovery key entry prompts.",
        ["ftue.analytics", "ftue.recovery-key"],
        ["DefaultFtueService", "AnalyticsOptIn", "EnterRecoveryKey"],
        [
            beh(
                "ftue.recovery-key.prompt",
                "ftue.recovery-key",
                ["new device / verification required"],
                ["enter recovery key when FTUE prompts"],
                "FTUE recovery key entry completes device verification path.",
                ["device verified or recovery accepted"],
            ),
            beh(
                "ftue.analytics.opt-in",
                "ftue.analytics",
                ["fresh install FTUE"],
                ["accept or decline analytics"],
                "Analytics preference persisted per upstream.",
                ["opt-in state stored"],
            ),
        ],
        [
            ev(
                "ftue.recovery-key.prompt",
                "ftue-recovery",
                "dual_pass_indirect",
                android=[f"{AUD}/elementx-android-recovery-v7/report.json"],
                harmony=[f"{AUD}/elementx-recovery-android-dual-v7/report.json"],
                summary="Recovery key entry verified in recovery dual-v7 (Android Enter recovery key → Device verified); FTUE-specific chrome not separately asserted.",
                limitation="Indirect: recovery feature path, not isolated FTUE presenter dual.",
            ),
            ev(
                "ftue.analytics.opt-in",
                "ftue-analytics",
                "unverified",
                summary="No dual analytics FTUE evidence.",
            ),
        ],
    )

    d["features/onboarding"] = domain(
        "login_account",
        "Onboarding / welcome before authenticated room list.",
        ["onboarding.welcome", "onboarding.continue"],
        ["OnBoardingNode", "OnBoardingPresenter", "DefaultOnBoardingEntryPoint"],
        [
            beh(
                "onboarding.welcome.continue",
                "onboarding.welcome",
                ["fresh install anonymous"],
                ["open app", "continue through onboarding toward login"],
                "Onboarding reaches account provider / login entry.",
                ["login entry reachable"],
            ),
        ],
        [
            ev(
                "onboarding.welcome.continue",
                "onboarding-to-login",
                "harmony_only",
                harmony=[
                    f"{AUD}/elementx-onboarding-rooms-v2/report.json",
                    f"{AUD}/elementx-account-rooms-v2/report.json",
                ],
                summary="Harmony onboarding/rooms discovery path documented; Android onboarding probes exist but dual product onboarding chrome not claimed.",
                limitation="Android onboarding probe packages are diagnostic; not promoted to dual_pass.",
            ),
        ],
    )

    d["libraries/session-storage"] = domain(
        "login_account",
        "Session persistence / multi-session store used by login cold restore.",
        ["session.store", "session.observe"],
        ["DatabaseSessionStore", "InMemorySessionStore", "LoggedInState"],
        [
            beh(
                "session.store.persist-restore",
                "session.store",
                ["successful login"],
                ["persist session", "cold start restore"],
                "Logged-in state restored from durable store.",
                ["LoggedIn after restore"],
                failure=["corrupt store fails closed"],
            ),
        ],
        [
            ev(
                "session.store.persist-restore",
                "session-store-cold",
                "dual_pass_indirect",
                android=[f"{AUD}/elementx-android-account-v5/report.json"],
                harmony=[f"{AUD}/elementx-account-rooms-v2/report.json"],
                summary="Cold session restore proven in account dual lineage; library unit mapped indirectly via product path.",
            ),
        ],
        H_BRIDGE,
    )

    d["libraries/encrypted-db"] = domain(
        "login_account",
        "SQLCipher / passphrase drivers for encrypted Matrix DB.",
        ["encrypted-db.open", "encrypted-db.reopen"],
        ["SqlCipherDriverFactory", "PassphraseProvider", "RandomSecretPassphraseProvider"],
        [
            beh(
                "encrypted-db.open.with-passphrase",
                "encrypted-db.open",
                ["valid session passphrase/key material"],
                ["open encrypted DB", "reopen after restart"],
                "Encrypted DB opens with stored passphrase; missing key fails closed.",
                ["DB open success", "missing key error"],
            ),
        ],
        [
            ev(
                "encrypted-db.open.with-passphrase",
                "encrypted-db-reopen",
                "dual_pass_indirect",
                android=[f"{AUD}/elementx-android-account-v5/report.json"],
                harmony=[f"{AUD}/elementx-account-rooms-v2/report.json"],
                summary="Encrypted SQLite cold reopen part of account-rooms / Android account evidence.",
            ),
        ],
        H_BRIDGE,
    )

    d["libraries/cryptography"] = domain(
        "login_account",
        "App-level AES/keystore helpers for Asset session secrets (not Megolm).",
        ["crypto.keystore", "crypto.aes"],
        ["AESEncryptionDecryptionService", "KeyStoreSecretKeyRepository"],
        [
            beh(
                "crypto.session-secret.roundtrip",
                "crypto.aes",
                ["device keystore available"],
                ["encrypt session blob", "decrypt after restart"],
                "Session secret round-trips via platform keystore/AES helpers.",
                ["decrypt succeeds after restart"],
            ),
        ],
        [
            ev(
                "crypto.session-secret.roundtrip",
                "crypto-session-secret",
                "dual_pass_indirect",
                android=[f"{AUD}/elementx-android-account-v5/report.json"],
                harmony=[f"{AUD}/elementx-account-rooms-v2/report.json"],
                summary="Asset/keystore session secret survival implied by cold restore dual evidence.",
            ),
        ],
        H_BRIDGE,
    )

    # --- room list / rooms ---
    d["features/roomlist"] = domain(
        "roomlist",
        "Room list, invites accept/decline, filters/search.",
        ["roomlist.chats", "roomlist.invite.accept", "roomlist.search"],
        ["AcceptInvite", "DeclineInvite", "DefaultRoomListPresenter", "ClearQuery"],
        [
            beh(
                "roomlist.invite.accept",
                "roomlist.invite.accept",
                ["authenticated", "pending invite from other account"],
                ["accept invite", "open room"],
                "Invite accepted; room appears and is joinable.",
                ["room in list", "timeline opens"],
            ),
            beh(
                "roomlist.encrypted-room.visible",
                "roomlist.chats",
                ["authenticated", "encrypted private room exists"],
                ["open chats list"],
                "Encrypted room metadata visible after sync.",
                ["room name/topic visible"],
            ),
            beh(
                "roomlist.search.query",
                "roomlist.search",
                ["multiple rooms"],
                ["enter search query", "clear query"],
                "Filter/search updates list; clear restores.",
                ["filtered results", "clear restores"],
            ),
        ],
        [
            ev(
                "roomlist.invite.accept",
                "invite-accept",
                "dual_pass",
                android=[f"{AUD}/elementx-android-chat-v13/report.json"],
                harmony=[f"{AUD}/elementx-timeline-native-v17/report.json"],
                summary="Harmony invite accept + Android join path in timeline/chat dual lineage.",
            ),
            ev(
                "roomlist.encrypted-room.visible",
                "roomlist-encrypted-visible",
                "dual_pass",
                android=[f"{AUD}/elementx-android-account-v5/report.json"],
                harmony=[f"{AUD}/elementx-account-rooms-v2/report.json"],
                summary="Encrypted private room create/list on Harmony; Android sync shows invites/rooms.",
            ),
            ev(
                "roomlist.search.query",
                "roomlist-search",
                "harmony_only",
                harmony=[f"{AUD}/elementx-account-rooms-v2/report.json"],
                summary="Harmony room search wired in product UI; Android dual search not separately reported.",
            ),
        ],
    )

    d["features/createroom"] = domain(
        "roomlist",
        "Create encrypted private room / start DM flows.",
        ["createroom.private", "createroom.invite"],
        ["CancelCreateRoom", "AddPeoplePresenter", "CreateRoom"],
        [
            beh(
                "createroom.private.encrypted",
                "createroom.private",
                ["authenticated"],
                ["create invite-only Megolm encrypted room", "set name/topic"],
                "Encrypted private room created; server confirms membership/encryption.",
                ["roomId", "encrypted=true", "name/topic"],
            ),
        ],
        [
            ev(
                "createroom.private.encrypted",
                "create-encrypted-private",
                "harmony_only",
                harmony=[
                    f"{AUD}/elementx-account-rooms-v2/report.json",
                    f"{AUD}/elementx-timeline-native-v17/report.json",
                ],
                summary="Harmony creates encrypted private rooms; Android side joins via invite rather than creating in cited duals.",
                limitation="Not dual_pass for create path; Android create-room UI dual open.",
            ),
        ],
    )

    d["features/invite"] = domain(
        "roomlist",
        "Invite accept/decline feature module.",
        ["invite.accept", "invite.decline"],
        ["AcceptDeclineInvitePresenter", "AcceptInvite", "ConfirmDeclineInvite"],
        [
            beh(
                "invite.accept.from-list",
                "invite.accept",
                ["pending invite"],
                ["accept"],
                "Membership joins; room usable.",
                ["joined membership"],
            ),
            beh(
                "invite.decline.from-list",
                "invite.decline",
                ["pending invite"],
                ["decline with confirm"],
                "Invite removed; room not joined.",
                ["invite gone"],
            ),
        ],
        [
            ev(
                "invite.accept.from-list",
                "invite-accept-feature",
                "dual_pass",
                android=[f"{AUD}/elementx-android-chat-v13/report.json"],
                harmony=[f"{AUD}/elementx-timeline-native-v17/report.json"],
                summary="Accept invite covered in timeline dual lineage.",
            ),
            ev(
                "invite.decline.from-list",
                "invite-decline",
                "unverified",
                summary="Decline path not dual-verified in cited reports.",
            ),
        ],
    )

    d["features/joinroom"] = domain(
        "roomlist",
        "Join / knock room by alias or link.",
        ["joinroom.alias", "joinroom.knock"],
        ["DefaultJoinRoomEntryPoint", "CanJoin", "CanKnock", "AcceptInvite"],
        [
            beh(
                "joinroom.by-alias",
                "joinroom.alias",
                ["public/joinable room alias"],
                ["resolve alias", "join"],
                "Join succeeds when allowed.",
                ["joined room"],
            ),
        ],
        [
            ev(
                "joinroom.by-alias",
                "join-by-alias",
                "unverified",
                summary="Alias join/knock not covered by private-invite dual evidence.",
            ),
        ],
    )

    d["features/leaveroom"] = domain(
        "roomlist",
        "Leave room confirmation flows.",
        ["leaveroom.confirm"],
        ["DefaultLeaveRoomPresenter", "Confirmation", "HideConfirmation"],
        [
            beh(
                "leaveroom.confirm.leave",
                "leaveroom.confirm",
                ["joined room"],
                ["leave with confirmation"],
                "Membership leaves; room removed from list after sync.",
                ["left membership", "absent from list"],
            ),
        ],
        [
            ev(
                "leaveroom.confirm.leave",
                "leave-room",
                "harmony_only",
                harmony=[f"{AUD}/elementx-account-rooms-v2/report.json"],
                summary="Harmony nativeLeave PASS in account-rooms-v2; Android leave dual not cited.",
            ),
        ],
    )

    # --- messages / timeline / media ---
    d["features/messages"] = domain(
        "messages_timeline",
        "Timeline send/edit/reply/react/redact + encrypted media types; core communication domain.",
        [
            "messages.timeline",
            "messages.send.text",
            "messages.edit",
            "messages.reply",
            "messages.react",
            "messages.redact",
            "messages.media.image",
            "messages.media.file",
            "messages.media.voice",
            "messages.media.richtext",
            "messages.members",
        ],
        [
            "ActionListPresenter",
            "AddAttachment",
            "AggregatedReaction",
            "Timeline",
            "MessageComposer",
        ],
        [
            beh(
                "messages.text.encrypted-send-recv",
                "messages.send.text",
                ["two accounts", "shared encrypted room"],
                ["A sends encrypted text", "B decrypts", "B replies", "cold start decrypt"],
                "E2EE text round-trip + cold decrypt on both clients.",
                ["ciphertext on server", "plaintext in UI", "cold decrypt"],
            ),
            beh(
                "messages.edit.react.reply.redact",
                "messages.edit",
                ["encrypted room with prior message"],
                ["edit", "react", "contextual reply", "redact"],
                "Edit/reaction/reply/redaction reflected locally and on server events.",
                ["edited body", "reaction aggregate", "reply context", "redacted"],
            ),
            beh(
                "messages.members.kick-ban-unban",
                "messages.members",
                ["room power levels allow moderation"],
                ["kick", "ban", "unban"],
                "Member moderation applies and syncs.",
                ["membership transitions"],
            ),
            beh(
                "messages.media.image.encrypted",
                "messages.media.image",
                ["encrypted room", "image fixture"],
                ["send encrypted image", "peer decrypt/render", "viewer save/share", "cold decrypt"],
                "Encrypted image send/render/cold decrypt dual.",
                ["Image content-desc", "server ciphertext only"],
            ),
            beh(
                "messages.media.file.encrypted",
                "messages.media.file",
                ["encrypted room", "file fixture"],
                ["send encrypted file", "peer open/save/share", "cold decrypt"],
                "Encrypted file send/render/cold decrypt dual.",
                ["filename visible", "server ciphertext only"],
            ),
            beh(
                "messages.media.voice.encrypted",
                "messages.media.voice",
                ["encrypted room"],
                ["send voice message", "peer play", "cold decrypt"],
                "Encrypted voice send/play/cold decrypt dual.",
                ["Voice message content-desc", "Play"],
            ),
            beh(
                "messages.media.richtext.encrypted",
                "messages.media.richtext",
                ["encrypted room"],
                ["send HTML formatted body", "peer render emphasis", "cold decrypt"],
                "Encrypted rich text formatted_body dual.",
                ["formatted emphasis visible", "server ciphertext only"],
            ),
            beh(
                "messages.threads.full",
                "messages.timeline",
                ["room with thread support"],
                ["open thread", "reply in thread"],
                "Threads behave per upstream v0.5.0.",
                ["thread timeline"],
            ),
        ],
        [
            ev(
                "messages.text.encrypted-send-recv",
                "timeline-text-dual",
                "dual_pass",
                android=[f"{AUD}/elementx-android-chat-v13/report.json"],
                harmony=[f"{AUD}/elementx-timeline-native-v17/report.json"],
                summary="timeline-native-v17 + android-chat-v13 encrypted send/recv + cold decrypt PASS.",
            ),
            ev(
                "messages.edit.react.reply.redact",
                "timeline-actions-dual",
                "dual_pass",
                android=[f"{AUD}/elementx-android-chat-v13/report.json"],
                harmony=[f"{AUD}/elementx-timeline-native-v17/report.json"],
                summary="Edit/reaction/reply/redaction covered in timeline-v17 dual lineage.",
            ),
            ev(
                "messages.members.kick-ban-unban",
                "timeline-members",
                "harmony_only",
                harmony=[f"{AUD}/elementx-timeline-native-v17/report.json"],
                summary="Harmony member kick/ban/unban PASS in v17; Android moderation dual not separately asserted.",
            ),
            ev(
                "messages.media.image.encrypted",
                "media-image-dual-v7",
                "dual_pass",
                android=[f"{AUD}/elementx-android-media-v7/report.json"],
                harmony=[f"{AUD}/elementx-media-android-dual-v7/report.json"],
                summary="Encrypted image dual-v7 PASS both sides.",
            ),
            ev(
                "messages.media.file.encrypted",
                "media-file-dual-v4",
                "dual_pass",
                android=[f"{AUD}/elementx-android-file-v4/report.json"],
                harmony=[f"{AUD}/elementx-file-android-dual-v4/report.json"],
                summary="Encrypted file dual-v4 PASS both sides.",
            ),
            ev(
                "messages.media.voice.encrypted",
                "media-voice-dual-v2",
                "dual_pass",
                android=[f"{AUD}/elementx-android-voice-v2/report.json"],
                harmony=[f"{AUD}/elementx-voice-android-dual-v2/report.json"],
                summary="Encrypted voice dual-v2 PASS both sides.",
            ),
            ev(
                "messages.media.richtext.encrypted",
                "media-richtext-dual-v2",
                "dual_pass",
                android=[f"{AUD}/elementx-android-richtext-v2/report.json"],
                harmony=[f"{AUD}/elementx-richtext-android-dual-v2/report.json"],
                summary="Encrypted richtext dual-v2 PASS both sides.",
            ),
            ev(
                "messages.threads.full",
                "threads",
                "unverified",
                summary="Threads not covered by first-version dual evidence (later task slices only).",
            ),
        ],
        H_BRIDGE,
    )

    d["libraries/textcomposer"] = domain(
        "messages_timeline",
        "Rich text composer / formatting used by encrypted richtext send path.",
        ["composer.plain", "composer.richhtml"],
        ["ElementRichTextEditorStyle", "FormattingOptionState", "Edit"],
        [
            beh(
                "composer.richhtml.send",
                "composer.richhtml",
                ["encrypted room"],
                ["compose HTML formatted message", "send"],
                "formatted_body transmitted and rendered by peer.",
                ["emphasis rendered"],
            ),
        ],
        [
            ev(
                "composer.richhtml.send",
                "composer-richtext-dual",
                "dual_pass",
                android=[f"{AUD}/elementx-android-richtext-v2/report.json"],
                harmony=[f"{AUD}/elementx-richtext-android-dual-v2/report.json"],
                summary="Richtext dual covers HTML composer send path.",
            ),
        ],
    )

    d["libraries/voicerecorder"] = domain(
        "voice",
        "Voice message recorder feeding send_voice_message.",
        ["voice.record", "voice.send"],
        ["DefaultEncoder", "AndroidAudioReader", "AudioLevelCalculator"],
        [
            beh(
                "voice.record-and-send.encrypted",
                "voice.send",
                ["mic permission", "encrypted room"],
                ["record", "send voice message", "peer play"],
                "Encrypted voice delivered and playable.",
                ["Voice message", "Play"],
            ),
        ],
        [
            ev(
                "voice.record-and-send.encrypted",
                "voice-dual-v2",
                "dual_pass",
                android=[f"{AUD}/elementx-android-voice-v2/report.json"],
                harmony=[f"{AUD}/elementx-voice-android-dual-v2/report.json"],
                summary="Voice dual-v2 PASS; Harmony used send_voice_message native path.",
                limitation="Recorder UI parity matrix beyond send/play not claimed.",
            ),
        ],
    )

    d["libraries/mediapickers"] = domain(
        "media",
        "Media/file pickers for attachments.",
        ["picker.image", "picker.file"],
        ["ComposePickerLauncher", "Image", "File", "Camera"],
        [
            beh(
                "picker.image.select",
                "picker.image",
                ["storage/camera permission as required"],
                ["pick image for encrypted send"],
                "Picker returns image usable by upload/send pipeline.",
                ["image attached"],
            ),
        ],
        [
            ev(
                "picker.image.select",
                "picker-image-indirect",
                "dual_pass_indirect",
                android=[f"{AUD}/elementx-android-media-v7/report.json"],
                harmony=[f"{AUD}/elementx-media-android-dual-v7/report.json"],
                summary="Image dual implies picker/fixture input; dedicated picker UX dual not isolated.",
            ),
        ],
    )

    d["libraries/mediaupload"] = domain(
        "media",
        "Media pre-process / upload quality pipeline.",
        ["upload.image", "upload.file"],
        ["AndroidMediaPreProcessor", "ImageCompressionResult"],
        [
            beh(
                "upload.encrypted.image",
                "upload.image",
                ["image selected"],
                ["preprocess", "encrypted upload/send"],
                "Upload completes; peer can decrypt media.",
                ["encrypted event", "peer render"],
            ),
            beh(
                "upload.quality.variants",
                "upload.image",
                ["quality settings available"],
                ["change upload quality", "send"],
                "Quality setting affects preprocess per upstream.",
                ["size/quality change observed"],
            ),
        ],
        [
            ev(
                "upload.encrypted.image",
                "upload-image-dual",
                "dual_pass_indirect",
                android=[f"{AUD}/elementx-android-media-v7/report.json"],
                harmony=[f"{AUD}/elementx-media-android-dual-v7/report.json"],
                summary="Encrypted image dual covers upload/send success.",
            ),
            ev(
                "upload.quality.variants",
                "upload-quality",
                "unverified",
                summary="Media upload quality matrix (task 10 slice) not dual-verified for v0.5.0 shared client.",
            ),
        ],
    )

    d["libraries/mediaviewer"] = domain(
        "media",
        "In-app media viewer save/share/open.",
        ["viewer.image", "viewer.file"],
        ["AndroidLocalMediaActions", "ExoPlayerWrapper", "FileExtensionExtractor"],
        [
            beh(
                "viewer.image.save-share",
                "viewer.image",
                ["decrypted image in timeline"],
                ["open viewer", "Save", "Share"],
                "Viewer actions available after decrypt.",
                ["Save/Share reachable"],
            ),
            beh(
                "viewer.file.open-save-share",
                "viewer.file",
                ["decrypted file in timeline"],
                ["open viewer", "Open with/Save/Share"],
                "File viewer actions available.",
                ["Open with/Save/Share"],
            ),
        ],
        [
            ev(
                "viewer.image.save-share",
                "viewer-image-dual",
                "dual_pass",
                android=[f"{AUD}/elementx-android-media-v7/report.json"],
                harmony=[f"{AUD}/elementx-media-android-dual-v7/report.json"],
                summary="Android media-v7 asserts Save/Share; Harmony render path in dual-v7.",
            ),
            ev(
                "viewer.file.open-save-share",
                "viewer-file-dual",
                "dual_pass",
                android=[f"{AUD}/elementx-android-file-v4/report.json"],
                harmony=[f"{AUD}/elementx-file-android-dual-v4/report.json"],
                summary="Android file-v4 Open with/Save/Share; Harmony file dual render.",
            ),
        ],
    )

    d["libraries/mediaplayer"] = domain(
        "media",
        "Audio/media player for voice messages.",
        ["player.voice"],
        ["DefaultMediaPlayer", "SimplePlayer"],
        [
            beh(
                "player.voice.play",
                "player.voice",
                ["decrypted voice message"],
                ["press Play"],
                "Playback starts per upstream controls.",
                ["Play control works"],
            ),
        ],
        [
            ev(
                "player.voice.play",
                "player-voice-dual",
                "dual_pass",
                android=[f"{AUD}/elementx-android-voice-v2/report.json"],
                harmony=[f"{AUD}/elementx-voice-android-dual-v2/report.json"],
                summary="Android voice-v2 Play control; Harmony voice render dual.",
            ),
        ],
    )

    # --- secure backup / recovery ---
    d["features/securebackup"] = domain(
        "securebackup",
        "Recovery key enable/verify and secure backup.",
        ["securebackup.enable", "securebackup.recover", "securebackup.verify-device"],
        ["CreateRecoveryKey", "CreateNewRecoveryKey", "Change"],
        [
            beh(
                "securebackup.enable.recovery-key",
                "securebackup.enable",
                ["authenticated encrypted session"],
                ["enable recovery", "store recovery key"],
                "Recovery enabled; key material available for handoff.",
                ["recovery enabled", "key present"],
            ),
            beh(
                "securebackup.recover.verify-device",
                "securebackup.recover",
                ["recovery key from enable handoff", "second device/account session"],
                ["enter recovery key", "observe Device verified", "cold start without re-prompt"],
                "Device verified via recovery key; session persists.",
                ["Device verified", "Chats reachable", "no re-prompt after cold start"],
            ),
            beh(
                "securebackup.reset.identity",
                "securebackup.enable",
                ["identity reset required"],
                ["reset cryptographic identity"],
                "Identity reset completes per upstream.",
                ["new identity"],
            ),
        ],
        [
            ev(
                "securebackup.enable.recovery-key",
                "recovery-enable-dual-v7",
                "dual_pass",
                android=[f"{AUD}/elementx-android-recovery-v7/report.json"],
                harmony=[f"{AUD}/elementx-recovery-android-dual-v7/report.json"],
                summary="Harmony enableRecovery + handoff; Android consumes key in dual-v7.",
            ),
            ev(
                "securebackup.recover.verify-device",
                "recovery-verify-dual-v7",
                "dual_pass",
                android=[f"{AUD}/elementx-android-recovery-v7/report.json"],
                harmony=[f"{AUD}/elementx-recovery-android-dual-v7/report.json"],
                summary="Android Enter recovery key → Device verified → Chats/cold start; Harmony recover-before-handoff.",
            ),
            ev(
                "securebackup.reset.identity",
                "identity-reset",
                "unverified",
                summary="Identity reset (task 16) not dual-verified in this SPEC-01 batch.",
            ),
        ],
        H_BRIDGE,
    )

    # --- call / notify ---
    d["features/call"] = domain(
        "call",
        "Call notification stub vs real Element Call VoIP — keep honest.",
        ["call.notify", "call.element-call-voip"],
        ["ActiveCallManager", "CallNotificationData", "CallForegroundService", "CallScreenEvents"],
        [
            beh(
                "call.notify.m-call-notify",
                "call.notify",
                ["encrypted room", "authenticated"],
                ["send_call_notification_if_needed", "observe timeline Call started"],
                "m.call.notify event decrypts in timeline; server stores ciphertext in E2EE room.",
                ["timeline Call started", "server ciphertext only"],
            ),
            beh(
                "call.element-call.voip-media",
                "call.element-call-voip",
                ["Element Call / WebRTC available"],
                ["place real A/V call", "bidirectional media"],
                "Real Element Call VoIP media connects both ways.",
                ["audio/video media"],
                harmony=[],
            ),
        ],
        [
            ev(
                "call.notify.m-call-notify",
                "call-notify-v2",
                "harmony_only",
                harmony=[f"{AUD}/elementx-call-native-v2/report.json"],
                summary="call-native-v2 PASS for m.call.notify stub + timeline decrypt; ringRtc=false voipMedia=false.",
                limitation="NOT Element Call WebView / VoIP media. No Android dual for notify stub.",
            ),
            ev(
                "call.element-call.voip-media",
                "element-call-voip",
                "blocked",
                summary="Real Element Call / VoIP media not implemented or dual-verified; notify stub must not be promoted.",
                blocker="element-call-voip-not-verified",
                limitation="Do not treat call-native-v2 as VoIP dual_pass.",
            ),
        ],
    )

    # --- push ---
    d["libraries/push"] = domain(
        "push",
        "Push registration helpers; OS delivery is a separate unverified behavior.",
        ["push.set-pusher", "push.os-delivery"],
        [
            "DefaultGetCurrentPushProvider",
            "DefaultActiveNotificationsProvider",
            "CallNotificationEventResolver",
        ],
        [
            beh(
                "push.http.set-and-delete-pusher",
                "push.set-pusher",
                ["authenticated", "HTTPS push gateway stub"],
                ["register pusher", "GET /pushers verify", "delete pusher"],
                "HTTP pusher registered and removed on homeserver.",
                ["pusher present then absent"],
            ),
            beh(
                "push.os.delivery-and-tap-route",
                "push.os-delivery",
                ["OS push provider configured"],
                ["receive OS push", "tap notification", "route to room"],
                "OS push delivered and routes into correct room.",
                ["notification received", "room opened"],
                harmony=[],
            ),
        ],
        [
            ev(
                "push.http.set-and-delete-pusher",
                "push-http-v2",
                "harmony_only",
                harmony=[f"{AUD}/elementx-push-native-v2/report.json"],
                summary="push-native-v2 registers/deletes HTTP pusher via set_pusher; verified with GET /pushers.",
                limitation="No OS push delivery; no Android dual.",
            ),
            ev(
                "push.os.delivery-and-tap-route",
                "push-os-delivery",
                "blocked",
                summary="OS push delivery / background sync / tap routing not verified; HTTP pusher ≠ OS delivery.",
                blocker="os-push-delivery-unverified",
            ),
        ],
    )

    d["libraries/pushproviders"] = domain(
        "push",
        "Firebase / UnifiedPush provider wiring.",
        ["pushproviders.firebase", "pushproviders.unifiedpush"],
        ["DefaultFirebaseNewTokenHandler", "DefaultRegisterUnifiedPushUseCase"],
        [
            beh(
                "pushproviders.token.register",
                "pushproviders.firebase",
                ["Play services or UnifiedPush distributor"],
                ["obtain token", "register with client"],
                "Provider token registered for push.",
                ["token registered"],
            ),
        ],
        [
            ev(
                "pushproviders.token.register",
                "pushproviders-token",
                "unverified",
                summary="No dual OS push provider registration evidence for Harmony shared client.",
            ),
        ],
    )

    d["libraries/pushstore"] = domain(
        "push",
        "Push client secret / user push store.",
        ["pushstore.secret"],
        ["DataStorePushClientSecretStore", "DefaultUserPushStoreFactory"],
        [
            beh(
                "pushstore.secret.persist",
                "pushstore.secret",
                ["push enabled"],
                ["persist client secret", "re-read after restart"],
                "Push client secret survives restart.",
                ["secret stable"],
            ),
        ],
        [
            ev(
                "pushstore.secret.persist",
                "pushstore-secret",
                "unverified",
                summary="Push store persistence not dual-verified.",
            ),
        ],
    )

    # --- settings / profile / SAS ---
    d["features/preferences"] = domain(
        "settings",
        "Settings / preferences including display name; pushrules write blocked on Dendrite.",
        ["settings.identity", "settings.displayname", "settings.pushrules"],
        ["AdvancedSettings", "About", "AcceptableUsePolicy"],
        [
            beh(
                "settings.identity.show",
                "settings.identity",
                ["authenticated"],
                ["open settings"],
                "Shows userId and deviceId matching server.",
                ["userId", "deviceId"],
            ),
            beh(
                "settings.displayname.set",
                "settings.displayname",
                ["authenticated"],
                ["set display name", "GET /profile verify"],
                "Display name updated on homeserver.",
                ["profile displayname matches"],
            ),
            beh(
                "settings.pushrules.write",
                "settings.pushrules",
                ["authenticated", "homeserver with spec-compliant pushrules API"],
                ["toggle notification rule enabled/actions", "re-read"],
                "Push rules persist and round-trip.",
                ["rule state matches"],
            ),
        ],
        [
            ev(
                "settings.identity.show",
                "settings-identity-v3",
                "harmony_only",
                harmony=[f"{AUD}/elementx-settings-native-v3/report.json"],
                summary="settings-native-v3 shows userId/deviceId verified via GET /devices; fullSettings=false.",
                limitation="No Android settings dual.",
            ),
            ev(
                "settings.displayname.set",
                "settings-displayname-v3",
                "harmony_only",
                harmony=[f"{AUD}/elementx-settings-native-v3/report.json"],
                summary="set_display_name verified via GET /profile in settings-native-v3.",
            ),
            ev(
                "settings.pushrules.write",
                "settings-pushrules-v6",
                "blocked",
                harmony=[f"{AUD}/elementx-settings-native-v6/report.json"],
                summary="settings-native-v6 FAIL: Dendrite pushrules enabled/actions reject Matrix-spec JSON (M_BAD_JSON).",
                blocker="dendrite-pushrules-non-spec-json",
                limitation="Do not invent dual_pass; needs compatible homeserver for write path.",
            ),
        ],
    )

    d["features/userprofile"] = domain(
        "settings",
        "User profile / block user / avatar preview.",
        ["userprofile.view", "userprofile.block"],
        ["AvatarPreview", "BlockUser", "ConfirmationDialog"],
        [
            beh(
                "userprofile.displayname.visible",
                "userprofile.view",
                ["other user in room"],
                ["open user profile"],
                "Profile shows display name / avatar per upstream.",
                ["profile chrome"],
            ),
            beh(
                "userprofile.block-user",
                "userprofile.block",
                ["other user"],
                ["block user", "confirm"],
                "User ignored/blocked; DMs suppressed per upstream.",
                ["blocked state"],
            ),
        ],
        [
            ev(
                "userprofile.displayname.visible",
                "userprofile-display",
                "harmony_only",
                harmony=[f"{AUD}/elementx-settings-native-v3/report.json"],
                summary="Own display name set verified; other-user profile matrix not dual-covered.",
                limitation="Indirect/partial — own display name only.",
            ),
            ev(
                "userprofile.block-user",
                "userprofile-block",
                "unverified",
                summary="Ignore/block user not dual-verified.",
            ),
        ],
    )

    d["features/verifysession"] = domain(
        "settings",
        "Interactive SAS / emoji verification — known FFI blocker on 0.2.34.",
        ["verifysession.sas.request", "verifysession.sas.respond"],
        [
            "AcceptChallenge",
            "ChallengeReceived",
            "AwaitingOtherDeviceResponse",
            "Completed",
            "Canceled",
        ],
        [
            beh(
                "verifysession.sas.request-side",
                "verifysession.sas.request",
                ["two devices same user"],
                ["start SAS from new device"],
                "Requester can start verification challenge.",
                ["challenge UI"],
            ),
            beh(
                "verifysession.sas.respond-complete",
                "verifysession.sas.respond",
                ["incoming SAS request on other device"],
                ["accept", "compare emoji", "confirm both sides"],
                "Full interactive SAS completes both sides.",
                ["both devices verified"],
            ),
        ],
        [
            ev(
                "verifysession.sas.request-side",
                "sas-request",
                "blocked",
                harmony=[f"{AUD}/elementx-sas-native-v1/report.json"],
                summary="sas-native-v1 documents SessionVerificationController requester-only surface on matrix-sdk-ffi 0.2.34.",
                blocker="sas-responder-api-missing-from-ffi",
            ),
            ev(
                "verifysession.sas.respond-complete",
                "sas-respond-complete",
                "blocked",
                harmony=[f"{AUD}/elementx-sas-native-v1/report.json"],
                summary="Interactive SAS cannot complete: FFI lacks responder accept/incoming API. Do NOT invent dual_pass.",
                blocker="sas-responder-api-missing-from-ffi",
            ),
        ],
    )

    # --- matrix library / shell ---
    d["libraries/matrix"] = domain(
        "matrix_library",
        "Matrix Rust SDK FFI surface used by shared client (login, rooms, timeline, media, recovery).",
        ["matrix.client", "matrix.sync", "matrix.timeline", "matrix.encryption"],
        ["Client", "Room", "Timeline", "Encryption", "SessionVerificationController"],
        [
            beh(
                "matrix.sdk.abi-and-rebuild",
                "matrix.client",
                ["OHOS native lib built from pinned 0.2.34"],
                ["load libmatrixclient", "ABI contract checks"],
                "Pinned SDK loads; formal rebuild receipt matches inputs.",
                ["ABI contract", "receipt match"],
            ),
            beh(
                "matrix.sdk.product-flows",
                "matrix.sync",
                ["private Dendrite"],
                ["login", "sync rooms", "E2EE timeline", "media", "recovery"],
                "SDK supports cited product flows on both platforms where dual evidence exists.",
                ["flows succeed under linked reports"],
            ),
            beh(
                "matrix.sdk.sas-responder-api",
                "matrix.encryption",
                ["two devices"],
                ["attempt full SAS"],
                "FFI exposes request+respond APIs needed for interactive SAS.",
                ["SAS complete"],
            ),
        ],
        [
            ev(
                "matrix.sdk.abi-and-rebuild",
                "matrix-rebuild-formal-v1",
                "harmony_only",
                harmony=[f"{AUD}/elementx-rebuild-formal-v1/report.json"],
                summary="Formal HAP rebuild 28/28 receipt; libmatrixclient dual-ABI rebuild. Device smoke SKIPPED (hdc empty).",
                limitation="Build/receipt evidence, not behavior dual.",
            ),
            ev(
                "matrix.sdk.product-flows",
                "matrix-product-flows",
                "dual_pass_indirect",
                android=[
                    f"{AUD}/elementx-android-chat-v13/report.json",
                    f"{AUD}/elementx-android-media-v7/report.json",
                    f"{AUD}/elementx-android-recovery-v7/report.json",
                ],
                harmony=[
                    f"{AUD}/elementx-timeline-native-v17/report.json",
                    f"{AUD}/elementx-media-android-dual-v7/report.json",
                    f"{AUD}/elementx-recovery-android-dual-v7/report.json",
                ],
                summary="SDK product flows covered indirectly by timeline/media/recovery duals.",
            ),
            ev(
                "matrix.sdk.sas-responder-api",
                "matrix-sas-api",
                "blocked",
                harmony=[f"{AUD}/elementx-sas-native-v1/report.json"],
                summary="0.2.34 FFI missing responder APIs for interactive SAS.",
                blocker="sas-responder-api-missing-from-ffi",
            ),
        ],
        H_BRIDGE,
    )

    d["libraries/network"] = domain(
        "matrix_library",
        "HTTP/network stack for Matrix client.",
        ["network.homeserver", "network.retry"],
        ["Network"],
        [
            beh(
                "network.homeserver.reachable",
                "network.homeserver",
                ["homeserver URL"],
                ["discover", "login"],
                "Network path reaches homeserver; failures surface.",
                ["discovery/login network success or error"],
            ),
        ],
        [
            ev(
                "network.homeserver.reachable",
                "network-homeserver",
                "dual_pass_indirect",
                android=[f"{AUD}/elementx-android-account-v5/report.json"],
                harmony=[f"{AUD}/elementx-account-rooms-v2/report.json"],
                summary="Homeserver reachability implied by successful dual login lineage.",
            ),
        ],
        H_BRIDGE,
    )

    d["app"] = domain(
        "shell",
        "Application root / bindings / session component factory.",
        ["app.launch", "app.session-component"],
        ["AppBindings", "AppComponent", "DefaultSessionComponentFactory"],
        [
            beh(
                "app.launch.cold-start",
                "app.launch",
                ["installed HAP/APK"],
                ["cold launch"],
                "App launches to onboarding or restored session.",
                ["UI visible"],
            ),
        ],
        [
            ev(
                "app.launch.cold-start",
                "app-launch-rebuild",
                "harmony_only",
                harmony=[
                    f"{AUD}/elementx-rebuild-formal-v1/report.json",
                    f"{AUD}/elementx-account-rooms-v2/report.json",
                ],
                summary="Formal rebuild + account flows prove Harmony launch; Android launch covered in account/chat packs but shell dual not isolated.",
                limitation="hdc smoke SKIPPED on formal rebuild day.",
            ),
        ],
    )

    d["appnav"] = domain(
        "shell",
        "Root navigation graph for rooms/settings/create.",
        ["appnav.root", "appnav.room"],
        ["CreateRoom", "Details", "AccountNotVerified", "BugReport"],
        [
            beh(
                "appnav.chats-to-room",
                "appnav.room",
                ["authenticated with rooms"],
                ["open room from list", "back"],
                "Navigation to timeline and back works.",
                ["timeline visible", "back to list"],
            ),
        ],
        [
            ev(
                "appnav.chats-to-room",
                "appnav-room",
                "dual_pass_indirect",
                android=[f"{AUD}/elementx-android-chat-v13/report.json"],
                harmony=[f"{AUD}/elementx-timeline-native-v17/report.json"],
                summary="Room open navigation exercised by timeline duals.",
            ),
        ],
    )

    return d


GROUP_HINTS = {
    "anvilannotations": "foundation",
    "appconfig": "shell",
    "appicon": "shell",
    "features/analytics": "analytics",
    "features/cachecleaner": "foundation",
    "features/enterprise": "enterprise",
    "features/location": "location",
    "features/lockscreen": "security",
    "features/migration": "foundation",
    "features/networkmonitor": "network",
    "features/poll": "messages_timeline",
    "features/rageshake": "diagnostics",
    "features/roomaliasresolver": "roomlist",
    "features/roomdetails": "roomlist",
    "features/roomdirectory": "roomlist",
    "features/share": "platform",
    "features/viewfolder": "media",
    "libraries/androidutils": "foundation",
    "libraries/architecture": "foundation",
    "libraries/core": "foundation",
    "libraries/dateformatter": "foundation",
    "libraries/deeplink": "platform",
    "libraries/designsystem": "foundation",
    "libraries/di": "foundation",
    "libraries/eventformatter": "messages_timeline",
    "libraries/featureflag": "foundation",
    "libraries/fullscreenintent": "push",
    "libraries/indicator": "foundation",
    "libraries/maplibre-compose": "location",
    "libraries/matrixui": "matrix_library",
    "libraries/permissions": "platform",
    "libraries/preferences": "settings",
    "libraries/qrcode": "security",
    "libraries/roomselect": "roomlist",
    "libraries/testtags": "foundation",
    "libraries/troubleshoot": "diagnostics",
    "libraries/ui-strings": "foundation",
    "libraries/ui-utils": "foundation",
    "libraries/usersearch": "roomlist",
    "services/analytics": "analytics",
    "services/analyticsproviders": "analytics",
    "services/apperror": "foundation",
    "services/appnavstate": "shell",
    "services/toolbox": "foundation",
}


def thin_remaining_domain(unit_id: str, inv_unit: dict) -> dict:
    group = GROUP_HINTS.get(unit_id, "other")
    short = unit_id.replace("/", ".")
    types = (inv_unit.get("declaredTypes") or [])[:6]
    return domain(
        group,
        (
            f"First-version inventory unit `{unit_id}`; included for SPEC-01 completeness. "
            "No dual_pass claimed without linked native_dependency_migration reports."
        ),
        [f"{short}.entry", f"{short}.regression"],
        types or [unit_id],
        [
            beh(
                f"{short}.primary.entry",
                f"{short}.entry",
                ["v0.5.0 gplayDebug install", "applicable account/state"],
                ["reach Android production entry for this unit", "exercise primary user-visible or system path"],
                "Upstream Element X behavior for this module's primary entry.",
                ["entry reachable or documented system trigger"],
                harmony=[],
            ),
            beh(
                f"{short}.failure.recovery",
                f"{short}.regression",
                ["primary path available"],
                ["force failure/deny/offline as applicable", "recover"],
                "Failure and recovery match upstream semantics.",
                ["error surfaced", "recovery or documented hard-stop"],
                harmony=[],
            ),
            beh(
                f"{short}.harmony.mapping",
                f"{short}.entry",
                ["shared-client Harmony build"],
                ["locate Harmony production mapping"],
                "Mapped Harmony production code exists or gap recorded.",
                ["mapping or explicit not_mapped"],
                harmony=[],
            ),
        ],
        [
            ev(
                f"{short}.primary.entry",
                f"{short}-primary",
                "unverified",
                summary="No dual/native PASS report linked for this first-version unit in evidence batch.",
            ),
            ev(
                f"{short}.failure.recovery",
                f"{short}-failure",
                "unverified",
                summary="Failure/recovery matrix not dual-verified.",
            ),
            ev(
                f"{short}.harmony.mapping",
                f"{short}-mapping",
                "unverified",
                summary="not_mapped or unfinished shared-client mapping; do not invent dual_pass.",
            ),
        ],
        [],
    )


def main() -> None:
    first_ids = [u["id"] for u in COV["units"] if u.get("presentInFirstVersion")]
    assert len(first_ids) == 76, len(first_ids)
    inv_by = {u["id"]: u for u in INV["capabilityUnits"]}

    evidence = evidence_domains()
    missing = [i for i in evidence if i not in first_ids]
    if missing:
        raise SystemExit(f"evidence domains not in first-version: {missing}")

    remaining_ids = sorted(set(first_ids) - set(evidence))
    remaining = {uid: thin_remaining_domain(uid, inv_by[uid]) for uid in remaining_ids}

    evidence_seed = {
        **COMMON,
        "batchId": "elementx-v050-evidence-20261214",
        "domains": evidence,
    }
    remaining_seed = {
        **COMMON,
        "batchId": "elementx-v050-remaining-20261214",
        "domains": remaining,
    }

    out = HERE / "_seed"
    out.mkdir(parents=True, exist_ok=True)
    (out / "evidence-batch-20261214.json").write_text(
        json.dumps(evidence_seed, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
    (out / "remaining-batch-20261214.json").write_text(
        json.dumps(remaining_seed, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
    print(
        json.dumps(
            {
                "evidenceDomains": len(evidence),
                "remainingDomains": len(remaining),
                "total": len(evidence) + len(remaining),
                "firstVersion": 76,
            },
            indent=2,
        )
    )


if __name__ == "__main__":
    main()
