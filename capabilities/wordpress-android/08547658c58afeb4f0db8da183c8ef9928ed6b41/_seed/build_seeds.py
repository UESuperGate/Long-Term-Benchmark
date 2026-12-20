#!/usr/bin/env python3
"""Build WordPress 23.6 SPEC-01 evidence + remaining seed JSON files."""
from __future__ import annotations

import json
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
INV = json.loads(
    (ROOT / "audits/full_client_inventory_20261210/wordpress-android/23.6/inventory.json").read_text(
        encoding="utf-8"
    )
)
COV = json.loads(
    (ROOT / "clients/wordpress-android/provenance/coverage.json").read_text(encoding="utf-8")
)

COMMIT = "08547658c58afeb4f0db8da183c8ef9928ed6b41"
TREE = INV["tree"]
REF = "23.6"
VARIANT = "wordpressVanillaDebug"

R = {
    "native_v6": "audits/native_dependency_migration_20261210/wordpress-native-v6/report.json",
    "media_v3": "audits/native_dependency_migration_20261210/wordpress-media-native-v3/report.json",
    "variants_v2": "audits/native_dependency_migration_20261210/wordpress-media-variants-native-v2/report.json",
    "bg_upload": "audits/native_dependency_migration_20261210/wordpress-background-upload-native-v1/report.json",
    "bg_selected_upload": "audits/native_dependency_migration_20261210/wordpress-picked-background-upload-native-20261215-v2/report.json",
    "bg_selected_upload_harmony_pdf": "audits/native_dependency_migration_20261210/wordpress-background-upload-harmony-20261215-pdf-v1/report.json",
    "bg_selected_upload_android": "audits/native_dependency_migration_20261210/wordpress-background-upload-android-20261215-v7/report.json",
    "bg_upload_recovery": "audits/native_dependency_migration_20261210/wordpress-upload-recovery-native-20261215-v1/report.json",
    "bg_upload_interruption": "audits/native_dependency_migration_20261210/wordpress-active-upload-interruption-20261215-v2/report.json",
    "bg_upload_interruption_harmony_pdf": "audits/native_dependency_migration_20261210/wordpress-active-upload-interruption-20261215-pdf-v1/report.json",
    "bg_upload_interruption_android": "audits/native_dependency_migration_20261210/wordpress-active-upload-android-20261215-v1/report.json",
    "auth_rest": "audits/native_dependency_migration_20261210/wordpress-auth-rest-native-v5/report.json",
    "classic_v4": "audits/native_dependency_migration_20261210/wordpress-classic-native-v4/report.json",
    "classic_bg": "audits/native_dependency_migration_20261210/wordpress-classic-background-native-v1/report.json",
    "discovery_v3": "audits/native_dependency_migration_20261210/wordpress-android-selfhosted-discovery-v3/report.json",
    "editor_rest_proto": "audits/native_dependency_migration_20261210/wordpress-editor-rest-auth-protocol-v1/report.json",
    "prod_proto": "audits/native_dependency_migration_20261210/wordpress-production-protocol-v5/report.json",
    "auth_rest_proto": "audits/native_dependency_migration_20261210/wordpress-auth-rest-protocol-v1/report.json",
    "media_proto": "audits/native_dependency_migration_20261210/wordpress-media-protocol-v1/report.json",
    "variants_proto": "audits/native_dependency_migration_20261210/wordpress-media-variants-protocol-v1/report.json",
}

H_CORE = [
    "clients/wordpress-android/harmony/entry/src/main/ets/pages/Index.ets",
    "clients/wordpress-android/harmony/entry/src/main/ets/app/Runtime.ets",
    "clients/wordpress-android/harmony/entry/src/main/ets/core/WordPress.ts",
]
H_SECURE = H_CORE + [
    "clients/wordpress-android/harmony/entry/src/main/ets/platform/SecureCredentials.ets",
]
H_DRAFT = H_CORE + [
    "clients/wordpress-android/harmony/entry/src/main/ets/platform/NativeDrafts.ets",
    "clients/wordpress-android/harmony/entry/src/main/ets/core/Drafts.ts",
]
H_EDITOR = H_CORE + [
    "clients/wordpress-android/harmony/entry/src/main/ets/platform/BlockEditor.ets",
]
H_MEDIA = H_CORE + [
    "clients/wordpress-android/harmony/entry/src/main/ets/platform/MediaPicker.ets",
    "clients/wordpress-android/harmony/entry/src/main/ets/core/Content.ts",
]
H_UPLOAD = H_CORE + [
    "clients/wordpress-android/harmony/entry/src/main/ets/core/UploadQueue.ts",
    "clients/wordpress-android/harmony/entry/src/main/ets/entryability/EntryAbility.ets",
]
H_REST = H_CORE + [
    "clients/wordpress-android/harmony/entry/src/main/ets/core/SiteRest.ts",
    "clients/wordpress-android/harmony/entry/src/main/ets/platform/BlockEditor.ets",
]
H_NET = H_CORE + [
    "clients/wordpress-android/harmony/entry/src/main/ets/core/XmlRpc.ts",
    "clients/wordpress-android/harmony/entry/src/main/ets/platform/WordPressHttp.ets",
    "clients/wordpress-android/harmony/entry/src/main/ets/core/Discovery.ts",
]

inv_by = {u["id"]: u for u in INV["capabilityUnits"]}
first_ids = [u["id"] for u in COV["units"] if u.get("presentInFirstVersion")]


def symbols(unit_id: str, n: int = 6) -> list[str]:
    types = inv_by[unit_id].get("declaredTypes") or []
    return types[:n] if types else [unit_id.split("/")[-1]]


def beh(
    bid: str,
    entry: str,
    preconditions: list[str],
    actions: list[str],
    android_expected: str,
    observable: list[str],
    harmony_code: list[str] | None = None,
    failure: list[str] | None = None,
    delta: list[str] | None = None,
) -> dict:
    return {
        "id": bid,
        "entry": entry,
        "preconditions": preconditions,
        "actions": actions,
        "androidExpected": android_expected,
        "observable": observable,
        "allowedSystemDelta": delta or [],
        "failureBranches": failure or [],
        "harmonyCode": [
            p.replace("clients/wordpress-android/harmony/entry/src/main/ets/", "")
            if p.startswith("clients/wordpress-android/harmony/entry/src/main/ets/")
            else p
            for p in (harmony_code or [])
        ],
    }


def ev(
    behavior_id: str,
    scenario_id: str,
    status: str,
    summary: str,
    *,
    android: list[str] | None = None,
    harmony: list[str] | None = None,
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


COMMON = {
    "schemaVersion": 1,
    "projectId": "wordpress-android",
    "androidRef": REF,
    "androidCommit": COMMIT,
    "androidTree": TREE,
    "androidVariant": VARIANT,
    "agentResult": False,
    "taskBindingsChanged": False,
    "reviewDate": "2026-12-14",
    "commonSrc01": {
        "androidVariant": VARIANT,
        "productFlavorsKnown": ["wordpress", "jetpack", "wasabi", "jalapeno"],
        "buildTypesKnown": ["debug", "release"],
        "appModuleSourceSetsKnown": [
            "main",
            "wordpress",
            "jetpack",
            "release",
            "testJetpack",
        ],
        "sourceSetsNote": (
            "Inventory lists WordPress module sources under WordPress/* and libs/*. "
            "Locked shared-client Android variant is wordpressVanillaDebug. "
            "Full Gradle resolution, merged manifest, generated code, FluxC/login AAR "
            "closures, and Gutenberg Mobile gitlink ABI are NOT claimed."
        ),
        "baselinePath": "_sources/wordpress-baseline-236",
        "inventoryPath": "audits/full_client_inventory_20261210/wordpress-android/23.6/inventory.json",
        "knownFlagsDiscoverable": [
            "wordpressVanillaDebug is the locked shared-client Android variant in clients/wordpress-android/provenance/coverage.json.",
            "Self-hosted XML-RPC + Application Password / cookie+nonce REST used for private-site regressions when cited.",
            "Jetpack / WP.com OAuth and /jetpack/v4/connection remain blocked on private loopback; do not invent dual_pass.",
        ],
        "dependencyClosureClaimed": False,
    },
}


def evidence_domains() -> dict:
    domains: dict[str, dict] = {}

    domains["WordPress/sharedlogin"] = {
        "group": "login_auth",
        "inclusionRationale": (
            "First-version shared/self-hosted login; XML-RPC + encrypted credentials evidenced; "
            "WP.com OAuth/Jetpack marked blocked."
        ),
        "entryIds": [
            "sharedlogin.xmlrpc",
            "sharedlogin.cold-restore",
            "sharedlogin.logout",
            "sharedlogin.discovery",
            "sharedlogin.wpcom-oauth",
            "sharedlogin.jetpack",
        ],
        "androidSymbols": symbols("WordPress/sharedlogin"),
        "harmonyProductionCode": H_SECURE,
        "behaviors": [
            beh(
                "sharedlogin.xmlrpc.success",
                "sharedlogin.xmlrpc",
                ["anonymous", "private WordPress reachable", "valid MigrationAdmin"],
                ["enter site URL/credentials", "submit XML-RPC login", "select site"],
                "Self-hosted login succeeds; authenticated site chrome reachable.",
                ["authenticated session", "site picker or posts list"],
                H_SECURE,
                ["wrong password rejected", "site unreachable"],
            ),
            beh(
                "sharedlogin.session.cold-restore",
                "sharedlogin.cold-restore",
                ["prior successful XML-RPC login with encrypted credentials"],
                ["kill process", "cold start"],
                "Encrypted credentials restore authenticated session without re-prompt.",
                ["authenticated after cold start"],
                H_SECURE,
                ["missing key forces re-login"],
            ),
            beh(
                "sharedlogin.logout.persist-anonymous",
                "sharedlogin.logout",
                ["authenticated private-site session"],
                ["logout", "cold start"],
                "Logout clears session; cold start remains anonymous.",
                ["anonymous chrome after cold start"],
                H_SECURE,
                ["stale credentials restored"],
            ),
            beh(
                "sharedlogin.selfhosted.discovery-fallback",
                "sharedlogin.discovery",
                ["Android wordpressVanillaDebug or patched login 1.6.0 test APK", "private loopback site"],
                ["enter private site URL", "continue past WP.com site-info 400", "XML-RPC login"],
                "After real WP.com site-info 400, private self-hosted login path reaches site picker.",
                ["Username form", "XML-RPC auth", "site picker"],
                H_NET,
                ["fabricated site-info success"],
            ),
            beh(
                "sharedlogin.wpcom.oauth",
                "sharedlogin.wpcom-oauth",
                ["WP.com account / OAuth callback environment"],
                ["start WordPress.com OAuth / 2FA login"],
                "Upstream WordPress.com OAuth login completes.",
                ["WP.com authenticated session"],
                [],
                ["private-site substitute"],
            ),
            beh(
                "sharedlogin.jetpack.connection",
                "sharedlogin.jetpack",
                ["site with Jetpack remote connection"],
                ["query /jetpack/v4/connection", "exercise Jetpack-linked product path"],
                "Jetpack connection status available for linked product flows.",
                ["connection JSON"],
                [],
                ["404 on private site"],
            ),
        ],
        "evidence": [
            ev(
                "sharedlogin.xmlrpc.success",
                "native-v6-xmlrpc-login",
                "harmony_only",
                "Harmony wordpress-native-v6 PASS: private-site XML-RPC login + session before draft/comment work.",
                harmony=[R["native_v6"]],
                limitation="No matching unpatched Android product dual UI report for the same private-site login path.",
            ),
            ev(
                "sharedlogin.session.cold-restore",
                "native-v6-cold-restore",
                "harmony_only",
                "Harmony wordpress-native-v6 coldRestartSession=true with encrypted credentials.",
                harmony=[R["native_v6"]],
            ),
            ev(
                "sharedlogin.logout.persist-anonymous",
                "native-v6-logout",
                "harmony_only",
                "Harmony wordpress-native-v6 logoutPersisted=true; cold start anonymous.",
                harmony=[R["native_v6"]],
            ),
            ev(
                "sharedlogin.selfhosted.discovery-fallback",
                "android-selfhosted-discovery-v3",
                "android_only",
                "Android selfhosted-discovery-v3 PASS on patched login 1.6.0 APK: real WP.com site-info 400 → local XML-RPC → site picker.",
                android=[R["discovery_v3"]],
                limitation=(
                    "Uses modified login APK private-discovery fallback; does not close original unpatched "
                    "WP.com cloud discovery. Must not be promoted to dual_pass."
                ),
            ),
            ev(
                "sharedlogin.wpcom.oauth",
                "wpcom-oauth-blocked",
                "blocked",
                "WP.com OAuth/2FA not verifiable on private loopback; no fabricated cloud discovery.",
                blocker="wpcom-oauth-jetpack-blocked",
                limitation="Do not invent dual_pass for WP.com OAuth.",
            ),
            ev(
                "sharedlogin.jetpack.connection",
                "jetpack-connection-404",
                "blocked",
                "Private site /jetpack/v4/connection returns 404; Jetpack remote product paths blocked.",
                android=[R["discovery_v3"]],
                harmony=[R["editor_rest_proto"]],
                blocker="jetpack-v4-connection-404",
                limitation="Cited reports document 404 / not claimed; not a pass.",
            ),
        ],
    }

    domains["WordPress/ui/accounts"] = {
        "group": "login_auth",
        "inclusionRationale": "Accounts/login UI for self-hosted and WP.com continue paths.",
        "entryIds": ["accounts.selfhosted", "accounts.wpcom"],
        "androidSymbols": symbols("WordPress/ui/accounts"),
        "harmonyProductionCode": H_SECURE,
        "behaviors": [
            beh(
                "accounts.selfhosted.login-ui",
                "accounts.selfhosted",
                ["anonymous", "private WordPress reachable"],
                ["open login", "self-hosted credentials", "submit"],
                "Accounts UI completes self-hosted login to site selection.",
                ["authenticated site chrome"],
                H_SECURE,
            ),
            beh(
                "accounts.wpcom.continue-oauth",
                "accounts.wpcom",
                ["WP.com OAuth environment"],
                ["Continue with WordPress.com"],
                "WP.com OAuth continue path authenticates.",
                ["WP.com session"],
                [],
            ),
        ],
        "evidence": [
            ev(
                "accounts.selfhosted.login-ui",
                "native-v6-accounts-login",
                "harmony_only",
                "Harmony native-v6 exercises self-hosted login UI on private site.",
                harmony=[R["native_v6"]],
            ),
            ev(
                "accounts.wpcom.continue-oauth",
                "wpcom-continue-blocked",
                "blocked",
                "Continue-with-WP.com OAuth blocked without cloud OAuth/Jetpack test environment.",
                blocker="wpcom-oauth-jetpack-blocked",
            ),
        ],
    }

    domains["WordPress/ui/posts"] = {
        "group": "publishing",
        "inclusionRationale": "Posts draft/publish/conflict paths evidenced on private site (Harmony native).",
        "entryIds": [
            "posts.draft",
            "posts.cold-restore",
            "posts.conflict",
        ],
        "androidSymbols": symbols("WordPress/ui/posts"),
        "harmonyProductionCode": H_DRAFT,
        "behaviors": [
            beh(
                "posts.draft.save-server",
                "posts.draft",
                ["authenticated private site"],
                ["edit post", "save draft", "confirm server body"],
                "Draft persists to site with matching server body.",
                ["draft status", "server body match"],
                H_DRAFT,
            ),
            beh(
                "posts.draft.cold-restore",
                "posts.cold-restore",
                ["local autosaved draft"],
                ["force-stop", "cold start", "reopen draft"],
                "Local draft restores after cold start.",
                ["draft content restored"],
                H_DRAFT,
            ),
            beh(
                "posts.conflict.prevent-overwrite",
                "posts.conflict",
                ["server revision newer than local"],
                ["attempt save"],
                "Client prevents silent overwrite of newer server revision.",
                ["conflict UI / blocked overwrite"],
                H_DRAFT,
            ),
            beh(
                "posts.conflict.keep-local",
                "posts.conflict",
                ["conflict detected"],
                ["choose keep local", "confirm server"],
                "Explicit local resolution overwrites site with local body.",
                ["server matches local"],
                H_DRAFT,
            ),
            beh(
                "posts.conflict.take-site",
                "posts.conflict",
                ["conflict detected"],
                ["choose site version"],
                "Explicit site resolution loads site body into editor.",
                ["editor matches site"],
                H_DRAFT,
            ),
        ],
        "evidence": [
            ev(
                "posts.draft.save-server",
                "native-v6-draft",
                "harmony_only",
                "Harmony native-v6 nativeDraft status=draft with server confirmation.",
                harmony=[R["native_v6"]],
            ),
            ev(
                "posts.draft.cold-restore",
                "native-v6-local-draft-cold",
                "harmony_only",
                "Harmony native-v6 localDraftColdRestart=true.",
                harmony=[R["native_v6"]],
            ),
            ev(
                "posts.conflict.prevent-overwrite",
                "native-v6-conflict-prevent",
                "harmony_only",
                "Harmony native-v6 conflictPreventedOverwrite=true.",
                harmony=[R["native_v6"]],
            ),
            ev(
                "posts.conflict.keep-local",
                "native-v6-conflict-local",
                "harmony_only",
                "Harmony native-v6 conflictExplicitLocalResolution=true.",
                harmony=[R["native_v6"]],
            ),
            ev(
                "posts.conflict.take-site",
                "native-v6-conflict-site",
                "harmony_only",
                "Harmony native-v6 conflictSiteResolution=true.",
                harmony=[R["native_v6"]],
            ),
        ],
    }

    domains["WordPress/viewmodel/posts"] = {
        "group": "publishing",
        "inclusionRationale": "Posts viewmodel state for draft/conflict; evidenced indirectly via native posts flows.",
        "entryIds": ["viewmodel.posts.draft", "viewmodel.posts.conflict"],
        "androidSymbols": symbols("WordPress/viewmodel/posts"),
        "harmonyProductionCode": H_DRAFT,
        "behaviors": [
            beh(
                "viewmodel.posts.draft-state",
                "viewmodel.posts.draft",
                ["authenticated", "editor open"],
                ["mutate draft state", "persist"],
                "Viewmodel draft state survives save/restore.",
                ["draft state consistent"],
                H_DRAFT,
            ),
            beh(
                "viewmodel.posts.conflict-state",
                "viewmodel.posts.conflict",
                ["server/local divergence"],
                ["surface conflict", "apply resolution"],
                "Conflict state machine matches upstream resolution options.",
                ["conflict resolved"],
                H_DRAFT,
            ),
            beh(
                "viewmodel.posts.full-publish-settings",
                "viewmodel.posts.draft",
                ["draft ready"],
                ["exercise full publish settings / scheduling"],
                "Full publish settings/scheduling parity.",
                ["settings applied"],
                [],
            ),
        ],
        "evidence": [
            ev(
                "viewmodel.posts.draft-state",
                "native-v6-vm-draft",
                "harmony_only",
                "Draft state exercised in native-v6 posts flow (indirect viewmodel coverage).",
                harmony=[R["native_v6"]],
                limitation="No isolated ViewModel unit dual; inferred from native posts draft PASS.",
            ),
            ev(
                "viewmodel.posts.conflict-state",
                "native-v6-vm-conflict",
                "harmony_only",
                "Conflict resolutions exercised in native-v6 (indirect viewmodel coverage).",
                harmony=[R["native_v6"]],
            ),
            ev(
                "viewmodel.posts.full-publish-settings",
                "posts-publish-settings-unverified",
                "unverified",
                "Full publish settings/scheduling not dual-verified.",
            ),
        ],
    }

    domains["WordPress/ui/comments"] = {
        "group": "publishing",
        "inclusionRationale": "Comment moderate/edit/reply/trash on private site (Harmony native).",
        "entryIds": ["comments.moderate"],
        "androidSymbols": symbols("WordPress/ui/comments"),
        "harmonyProductionCode": H_CORE,
        "behaviors": [
            beh(
                "comments.approve",
                "comments.moderate",
                ["pending comment fixture"],
                ["approve", "confirm server status"],
                "Comment approved on server.",
                ["approved status"],
                H_CORE,
            ),
            beh(
                "comments.edit",
                "comments.moderate",
                ["existing comment"],
                ["edit body", "save", "confirm server"],
                "Edited comment body persists on server.",
                ["server body match"],
                H_CORE,
            ),
            beh(
                "comments.reply",
                "comments.moderate",
                ["parent comment"],
                ["reply with parent", "confirm server"],
                "Reply creates child comment with parent id.",
                ["parent linkage"],
                H_CORE,
            ),
            beh(
                "comments.trash",
                "comments.moderate",
                ["existing comment"],
                ["trash", "confirm server"],
                "Comment trashed on server.",
                ["trash status"],
                H_CORE,
            ),
        ],
        "evidence": [
            ev(
                "comments.approve",
                "native-v6-comment-approve",
                "harmony_only",
                "Harmony native-v6 nativeCommentApproval=true.",
                harmony=[R["native_v6"], R["media_v3"]],
            ),
            ev(
                "comments.edit",
                "native-v6-comment-edit",
                "harmony_only",
                "Harmony native-v6 nativeCommentEdit=true.",
                harmony=[R["native_v6"]],
            ),
            ev(
                "comments.reply",
                "native-v6-comment-reply",
                "harmony_only",
                "Harmony native-v6 nativeCommentReply=true.",
                harmony=[R["native_v6"]],
            ),
            ev(
                "comments.trash",
                "native-v6-comment-trash",
                "harmony_only",
                "Harmony native-v6 nativeCommentTrash=true.",
                harmony=[R["native_v6"]],
            ),
        ],
    }

    domains["WordPress/ui/media"] = {
        "group": "media",
        "inclusionRationale": "Media metadata/delete/variants/background upload selected Harmony paths.",
        "entryIds": [
            "media.metadata",
            "media.insert",
            "media.delete",
            "media.variants",
            "media.multiselect",
        ],
        "androidSymbols": symbols("WordPress/ui/media"),
        "harmonyProductionCode": H_MEDIA,
        "behaviors": [
            beh(
                "media.metadata.edit",
                "media.metadata",
                ["uploaded media item"],
                ["edit caption/title", "save", "confirm"],
                "Media metadata updates persist.",
                ["metadata match"],
                H_MEDIA,
            ),
            beh(
                "media.core-image.block-save",
                "media.insert",
                ["Gutenberg editor", "image available"],
                ["insert core/image", "save post", "confirm server HTML"],
                "Image block serializes and saves to server.",
                ["core/image in content"],
                H_MEDIA + H_EDITOR,
            ),
            beh(
                "media.delete.permanent",
                "media.delete",
                ["deletable media"],
                ["confirm permanent delete"],
                "Media removed from site library.",
                ["item gone"],
                H_MEDIA,
            ),
            beh(
                "media.variants.display",
                "media.variants",
                ["media with thumbnail/medium sizes"],
                ["open media detail", "read variant sizes"],
                "UI shows real media size variants from site.",
                ["thumbnail/medium listed"],
                H_MEDIA,
            ),
            beh(
                "media.album.multiselect-resume",
                "media.multiselect",
                ["album with multiple items", "interrupted upload"],
                ["multi-select", "cancel/retry/resume"],
                "Album multi-select with resume/retry parity.",
                ["queue progresses"],
                [],
            ),
        ],
        "evidence": [
            ev(
                "media.metadata.edit",
                "media-native-v3-metadata",
                "harmony_only",
                "Harmony media-native-v3 nativeMediaMetadata=true.",
                harmony=[R["media_v3"]],
            ),
            ev(
                "media.core-image.block-save",
                "media-native-v3-block-save",
                "harmony_only",
                "Harmony media-native-v3 nativeMediaCoreBlockSave=true.",
                harmony=[R["media_v3"]],
            ),
            ev(
                "media.delete.permanent",
                "media-native-v3-delete",
                "harmony_only",
                "Harmony media-native-v3 nativeMediaDeletion=true.",
                harmony=[R["media_v3"]],
            ),
            ev(
                "media.variants.display",
                "media-variants-native-v2",
                "harmony_only",
                "Harmony media-variants-native-v2 PASS: seeded medium/thumbnail variants in media detail UI.",
                harmony=[R["variants_v2"]],
            ),
            ev(
                "media.album.multiselect-resume",
                "media-multiselect-unverified",
                "unverified",
                "Album multi-select / breakpoint resume still open per client README.",
            ),
        ],
    }

    domains["WordPress/ui/mediapicker"] = {
        "group": "media",
        "inclusionRationale": "Media picker insert path evidenced via media-native; album multi-select open.",
        "entryIds": ["mediapicker.insert", "mediapicker.album"],
        "androidSymbols": symbols("WordPress/ui/mediapicker"),
        "harmonyProductionCode": H_MEDIA,
        "behaviors": [
            beh(
                "mediapicker.insert-image",
                "mediapicker.insert",
                ["editor open", "site media available"],
                ["open picker", "select image", "insert"],
                "Picker inserts image into editor/media flow.",
                ["image attached"],
                H_MEDIA,
            ),
            beh(
                "mediapicker.album-multiselect",
                "mediapicker.album",
                ["device album"],
                ["multi-select album items"],
                "Album multi-select parity with Android.",
                ["multiple items queued"],
                [],
            ),
        ],
        "evidence": [
            ev(
                "mediapicker.insert-image",
                "media-native-v3-picker",
                "harmony_only",
                "Harmony media-native-v3 exercises native media insert/picker path for core/image save.",
                harmony=[R["media_v3"]],
            ),
            ev(
                "mediapicker.album-multiselect",
                "mediapicker-album-unverified",
                "unverified",
                "Album multi-select not dual-verified.",
            ),
        ],
    }

    domains["WordPress/ui/uploads"] = {
        "group": "media",
        "inclusionRationale": "Native Android and Harmony device evidence covers background completion; Harmony also covers process death and explicit retry.",
        "entryIds": ["uploads.background", "uploads.resume"],
        "androidSymbols": symbols("WordPress/ui/uploads"),
        "harmonyProductionCode": H_UPLOAD,
        "behaviors": [
            beh(
                "uploads.background.queue-complete",
                "uploads.background",
                ["authenticated", "supported files are available in the native picker"],
                ["select files and queue background upload", "background app", "await completion", "confirm media IDs and download the results"],
                "Background upload completes with server media id.",
                ["Background upload complete", "The site returns distinct media IDs and matching original bytes"],
                H_UPLOAD,
            ),
            beh(
                "uploads.resume-after-kill",
                "uploads.resume",
                ["media uploads are queued without a request in flight"],
                ["kill while files are still queued", "restart and observe the original client behavior", "verify any server bytes"],
                "The client reconciles its unsent upload queue after process death.",
                ["observe what remains available for upload and whether the client submits automatically"],
                H_UPLOAD,
            ),
            beh(
                "uploads.interrupted.retry-after-restart",
                "uploads.resume",
                ["an authenticated file upload reached a real private site before media commit"],
                ["force-stop while the request is held before commit", "relaunch", "confirm the file remains available to retry", "explicitly retry and download the resulting media"],
                "An interrupted upload can be explicitly retried after a cold restart.",
                ["the first request did not commit", "the explicit retry creates exactly one matching attachment with the original bytes"],
                H_UPLOAD,
            ),
        ],
        "evidence": [
            ev(
                "uploads.background.queue-complete",
                "background-upload-native-v1",
                "dual_pass",
                "Both native clients selected and uploaded the same PNG and PDF to the real private site. At least the PDF committed after Android Home became the resumed activity; both Harmony files completed after leaving the app. Independent server readback matched the original bytes and the fixtures were removed.",
                android=[R["bg_selected_upload_android"]],
                harmony=[R["bg_upload"], R["bg_selected_upload"], R["bg_selected_upload_harmony_pdf"]],
                limitation="The Android private-site APK retains the existing discovery-only patch. The site's pre-commit fixture delayed the genuine PDF write; immediate-Home scheduling and process death are separate paths.",
            ),
            ev(
                "uploads.resume-after-kill",
                "uploads-resume-unverified",
                "harmony_only",
                "Harmony automatically restores files still queued at force-stop and uploads them to the real site.",
                harmony=[R["bg_upload_recovery"]],
                limitation="Original Android comparison for unsent queued media remains open.",
            ),
            ev(
                "uploads.interrupted.retry-after-restart",
                "interrupted-upload-explicit-retry-native-v1",
                "dual_pass",
                "Both Android and Harmony reopened with a retry action for the same system-selected PDF after force-stop before server commit. Explicit retry created a single matching server attachment in each run and the returned bytes matched the fixture. Both sites' test records were cleaned.",
                android=[R["bg_upload_interruption_android"]],
                harmony=[R["bg_upload_interruption"], R["bg_upload_interruption_harmony_pdf"]],
                limitation="The Android private-site APK retains the discovery-only patch. This scenario covers a pre-commit interruption and a full retry; offset resumption and a commit with lost acknowledgement are separate paths.",
            ),
        ],
    }

    domains["WordPress/ui/stockmedia"] = {
        "group": "media",
        "inclusionRationale": "Stock media unit present in first version; ledger partial via media work but stock-specific path unverified.",
        "entryIds": ["stockmedia.entry"],
        "androidSymbols": symbols("WordPress/ui/stockmedia"),
        "harmonyProductionCode": H_MEDIA,
        "behaviors": [
            beh(
                "stockmedia.browse-insert",
                "stockmedia.entry",
                ["stock media provider available"],
                ["browse stock", "insert into post"],
                "Stock media insert matches upstream.",
                ["stock item in content"],
                [],
            ),
            beh(
                "stockmedia.failure.offline",
                "stockmedia.entry",
                ["provider unreachable"],
                ["open stock media"],
                "Offline/error surfaced without crash.",
                ["error notice"],
                [],
            ),
        ],
        "evidence": [
            ev(
                "stockmedia.browse-insert",
                "stockmedia-unverified",
                "unverified",
                "Stock media browse/insert not separately verified; media variants evidence is site library sizes only.",
            ),
            ev(
                "stockmedia.failure.offline",
                "stockmedia-offline-unverified",
                "unverified",
                "Stock media failure path unverified.",
            ),
        ],
    }

    domains["libs/editor/editor"] = {
        "group": "editor",
        "inclusionRationale": "Classic TinyMCE + Gutenberg selected native paths; full Aztec/extensions open.",
        "entryIds": ["editor.classic", "editor.gutenberg", "editor.aztec"],
        "androidSymbols": symbols("libs/editor/editor"),
        "harmonyProductionCode": H_EDITOR,
        "behaviors": [
            beh(
                "editor.classic.tinymce-edit",
                "editor.classic",
                ["classic HTML content on private site"],
                ["edit via TinyMCE", "save", "confirm server"],
                "Classic HTML round-trips through TinyMCE.",
                ["server HTML match"],
                H_EDITOR,
            ),
            beh(
                "editor.classic.background-cold-restore",
                "editor.classic",
                ["classic editor dirty"],
                ["background app", "persist draft", "cold start restore", "save"],
                "Classic draft restores after background + cold start.",
                ["content restored", "server save ok"],
                H_EDITOR + H_DRAFT,
            ),
            beh(
                "editor.gutenberg.block-edit",
                "editor.gutenberg",
                ["block editor open"],
                ["type blocks", "serialize", "save"],
                "Gutenberg core block edit serializes and saves.",
                ["blocks in content"],
                H_EDITOR,
            ),
            beh(
                "editor.aztec.full-parity",
                "editor.aztec",
                ["Aztec editor path"],
                ["exercise Aztec-specific editing"],
                "Full Aztec parity with Android 23.6.",
                ["Aztec behaviors"],
                [],
            ),
        ],
        "evidence": [
            ev(
                "editor.classic.tinymce-edit",
                "classic-native-v4",
                "harmony_only",
                "Harmony classic-native-v4 nativeClassicEditing=true.",
                harmony=[R["classic_v4"]],
            ),
            ev(
                "editor.classic.background-cold-restore",
                "classic-background-native-v1",
                "harmony_only",
                "Harmony classic-background-native-v1 classicBackgroundColdRestore=true.",
                harmony=[R["classic_bg"]],
            ),
            ev(
                "editor.gutenberg.block-edit",
                "classic-native-v4-gutenberg",
                "harmony_only",
                "Harmony classic-native-v4 / media-native-v3 nativeGutenbergEditing=true.",
                harmony=[R["classic_v4"], R["media_v3"]],
            ),
            ev(
                "editor.aztec.full-parity",
                "aztec-unverified",
                "unverified",
                "Full Aztec/Jetpack mobile extensions not dual-verified.",
            ),
        ],
    }

    domains["libs/editor/editor/gutenberg"] = {
        "group": "editor",
        "inclusionRationale": "Gutenberg Mobile core + auth REST bridge selected Harmony/protocol paths.",
        "entryIds": ["gutenberg.blocks", "gutenberg.auth-rest"],
        "androidSymbols": symbols("libs/editor/editor/gutenberg"),
        "harmonyProductionCode": H_REST,
        "behaviors": [
            beh(
                "gutenberg.block-input-serialize",
                "gutenberg.blocks",
                ["block editor loaded"],
                ["input blocks", "serialize Unicode", "autosave"],
                "Core blocks serialize with Unicode; autosave works.",
                ["serialized content"],
                H_EDITOR,
            ),
            beh(
                "gutenberg.auth-rest.bridge",
                "gutenberg.auth-rest",
                ["authenticated site", "editor Verify REST"],
                ["reject bad creds", "auth success", "apiFetch users/me", "create draft via REST"],
                "Editor auth REST bridge reads profile and creates draft.",
                ["migrationadmin profile", "draft id>0"],
                H_REST,
            ),
            beh(
                "gutenberg.jetpack.extensions",
                "gutenberg.blocks",
                ["Jetpack mobile extensions"],
                ["load Jetpack blocks"],
                "Jetpack Gutenberg extensions available.",
                ["Jetpack blocks registered"],
                [],
            ),
        ],
        "evidence": [
            ev(
                "gutenberg.block-input-serialize",
                "media-native-v3-gutenberg",
                "harmony_only",
                "Harmony media-native-v3 Gutenberg editing + serialization PASS.",
                harmony=[R["media_v3"], R["classic_v4"]],
            ),
            ev(
                "gutenberg.auth-rest.bridge",
                "auth-rest-native-v5",
                "harmony_only",
                "Harmony auth-rest-native-v5 PASS: cookie/nonce or Application Password bridge for apiFetch + draft create.",
                harmony=[R["auth_rest"]],
                limitation="Host protocol wordpress-editor-rest-auth-protocol-v1 / auth-rest-protocol-v1 support the same REST surface but are not APK dual UI.",
            ),
            ev(
                "gutenberg.jetpack.extensions",
                "gutenberg-jetpack-ext-blocked",
                "blocked",
                "Jetpack Gutenberg extensions require Jetpack connection; private /jetpack/v4/connection 404.",
                harmony=[R["editor_rest_proto"]],
                blocker="jetpack-v4-connection-404",
            ),
        ],
    }

    domains["libs/image-editor/imageeditor"] = {
        "group": "media",
        "inclusionRationale": "Image editor library first-version unit; ledger partial via editor/media work but dedicated crop/edit unverified.",
        "entryIds": ["imageeditor.edit"],
        "androidSymbols": symbols("libs/image-editor/imageeditor"),
        "harmonyProductionCode": H_MEDIA,
        "behaviors": [
            beh(
                "imageeditor.crop-rotate",
                "imageeditor.edit",
                ["image selected"],
                ["crop/rotate", "apply", "save"],
                "Image editor transforms persist into media/post.",
                ["edited image used"],
                [],
            ),
            beh(
                "imageeditor.cancel",
                "imageeditor.edit",
                ["editor open"],
                ["cancel without apply"],
                "Cancel leaves original media unchanged.",
                ["original retained"],
                [],
            ),
        ],
        "evidence": [
            ev(
                "imageeditor.crop-rotate",
                "imageeditor-unverified",
                "unverified",
                "Dedicated image-editor crop/rotate not dual-verified.",
            ),
            ev(
                "imageeditor.cancel",
                "imageeditor-cancel-unverified",
                "unverified",
                "Image editor cancel path unverified.",
            ),
        ],
    }

    domains["WordPress/networking"] = {
        "group": "transport",
        "inclusionRationale": "XML-RPC/REST transport used by native and protocol audits on private site.",
        "entryIds": ["networking.xmlrpc", "networking.rest"],
        "androidSymbols": symbols("WordPress/networking"),
        "harmonyProductionCode": H_NET,
        "behaviors": [
            beh(
                "networking.xmlrpc.authenticated-roundtrip",
                "networking.xmlrpc",
                ["private WordPress", "valid credentials"],
                ["login", "posts/media/comments XML-RPC"],
                "Authenticated XML-RPC methods succeed with error mapping.",
                ["method responses"],
                H_NET,
            ),
            beh(
                "networking.rest.auth-session",
                "networking.rest",
                ["private WordPress"],
                ["wp-login + rest-nonce or Application Password", "authenticated REST"],
                "Authenticated REST session can read/write content.",
                ["users/me", "draft create"],
                H_REST,
            ),
            beh(
                "networking.wpcom.cloud-discovery",
                "networking.xmlrpc",
                ["unpatched Android", "private loopback URL"],
                ["WP.com /connect/site-info/"],
                "Cloud discovery accepts or correctly falls back for private hosts without patches.",
                ["discovery outcome"],
                [],
            ),
        ],
        "evidence": [
            ev(
                "networking.xmlrpc.authenticated-roundtrip",
                "native-v6-xmlrpc-transport",
                "harmony_only",
                "Harmony native-v6 + production-protocol lineage exercise authenticated XML-RPC on private site.",
                harmony=[R["native_v6"], R["prod_proto"]],
                limitation="production-protocol-v5 is host protocol evidence bundled with native UI transport use; not APK dual.",
            ),
            ev(
                "networking.rest.auth-session",
                "auth-rest-native-v5-transport",
                "harmony_only",
                "Harmony auth-rest-native-v5 + editor-rest-auth-protocol-v1 exercise authenticated REST.",
                harmony=[R["auth_rest"], R["editor_rest_proto"], R["auth_rest_proto"]],
            ),
            ev(
                "networking.wpcom.cloud-discovery",
                "wpcom-site-info-blocked",
                "blocked",
                "Unpatched WP.com site-info returns 400 for private loopback; cloud discovery blocked without fabrication.",
                android=[R["discovery_v3"]],
                blocker="wpcom-site-info-400-private-loopback",
            ),
        ],
    }

    # Jetpack / WP.com product domains — blocked honestly
    for uid, group, rationale, entries, blocker in [
        (
            "WordPress/ui/jetpack",
            "jetpack_wpcom",
            "Jetpack UI requires remote Jetpack connection.",
            ["jetpack.connection"],
            "jetpack-v4-connection-404",
        ),
        (
            "WordPress/ui/jetpackoverlay",
            "jetpack_wpcom",
            "Jetpack overlay depends on Jetpack/WP.com product linkage.",
            ["jetpack.overlay"],
            "jetpack-v4-connection-404",
        ),
        (
            "WordPress/ui/jetpackplugininstall",
            "jetpack_wpcom",
            "Jetpack plugin install flow requires Jetpack connection.",
            ["jetpack.plugin-install"],
            "jetpack-v4-connection-404",
        ),
        (
            "WordPress/reader",
            "jetpack_wpcom",
            "Reader depends on WP.com/Jetpack services.",
            ["reader.feed"],
            "jetpack-wpcom-product-blocked",
        ),
        (
            "WordPress/ui/reader",
            "jetpack_wpcom",
            "Reader UI depends on WP.com/Jetpack services.",
            ["reader.ui"],
            "jetpack-wpcom-product-blocked",
        ),
        (
            "WordPress/ui/notifications",
            "jetpack_wpcom",
            "Notifications depend on WP.com/Jetpack push/account services.",
            ["notifications.inbox"],
            "jetpack-wpcom-product-blocked",
        ),
        (
            "WordPress/ui/stats",
            "jetpack_wpcom",
            "Stats depend on Jetpack/WP.com stats services.",
            ["stats.dashboard"],
            "jetpack-wpcom-product-blocked",
        ),
    ]:
        bid = f"{('reader.ui' if uid == 'WordPress/ui/reader' else uid.split('/')[-1])}.primary"
        domains[uid] = {
            "group": group,
            "inclusionRationale": rationale + " Marked blocked; no fake dual_pass.",
            "entryIds": entries,
            "androidSymbols": symbols(uid),
            "harmonyProductionCode": H_CORE,
            "behaviors": [
                beh(
                    bid,
                    entries[0],
                    ["Jetpack/WP.com linked site"],
                    ["open production entry", "exercise primary path"],
                    "Upstream Jetpack/WP.com product behavior.",
                    ["feature usable"],
                    [],
                ),
                beh(
                    f"{('reader.ui' if uid == 'WordPress/ui/reader' else uid.split('/')[-1])}.oauth-or-connection",
                    entries[0],
                    ["OAuth or Jetpack connection"],
                    ["complete remote auth/connection"],
                    "Remote auth/connection succeeds.",
                    ["connected"],
                    [],
                ),
            ],
            "evidence": [
                ev(
                    bid,
                    f"{('reader.ui' if uid == 'WordPress/ui/reader' else uid.split('/')[-1])}-blocked",
                    "blocked",
                    f"{uid} blocked on private site without Jetpack/WP.com; /jetpack/v4/connection 404 documented.",
                    harmony=[R["editor_rest_proto"]],
                    android=[R["discovery_v3"]],
                    blocker=blocker,
                    limitation="Reports document blocker; not a pass.",
                ),
                ev(
                    f"{('reader.ui' if uid == 'WordPress/ui/reader' else uid.split('/')[-1])}.oauth-or-connection",
                    f"{('reader.ui' if uid == 'WordPress/ui/reader' else uid.split('/')[-1])}-oauth-blocked",
                    "blocked",
                    "WP.com OAuth / Jetpack connection not available for private loopback equivalence.",
                    blocker=blocker,
                ),
            ],
        }

    return domains


GROUP_RULES = [
    ("WordPress/ui/jetpack", "jetpack_wpcom"),
    ("WordPress/ui/reader", "jetpack_wpcom"),
    ("WordPress/ui/notifications", "jetpack_wpcom"),
    ("WordPress/ui/stats", "jetpack_wpcom"),
    ("WordPress/ui/blaze", "jetpack_wpcom"),
    ("WordPress/ui/domains", "site_management"),
    ("WordPress/ui/people", "site_management"),
    ("WordPress/ui/plugins", "site_management"),
    ("WordPress/ui/themes", "site_management"),
    ("WordPress/ui/plans", "site_management"),
    ("WordPress/ui/sitecreation", "site_management"),
    ("WordPress/ui/mysite", "site_management"),
    ("WordPress/ui/activitylog", "site_management"),
    ("WordPress/ui/pages", "publishing"),
    ("WordPress/ui/history", "publishing"),
    ("WordPress/ui/publicize", "publishing"),
    ("WordPress/ui/social", "publishing"),
    ("WordPress/ui/stories", "publishing"),
    ("WordPress/ui/layoutpicker", "publishing"),
    ("WordPress/ui/mlp", "publishing"),
    ("WordPress/ui/compose", "publishing"),
    ("WordPress/ui/media", "media"),
    ("WordPress/ui/photopicker", "media"),
    ("WordPress/ui/prefs", "settings"),
    ("WordPress/ui/about", "settings"),
    ("WordPress/ui/whatsnew", "settings"),
    ("WordPress/ui/debug", "diagnostics"),
    ("WordPress/ui/support", "support"),
    ("WordPress/ui/suggest", "foundation"),
    ("WordPress/ui/suggestion", "foundation"),
    ("WordPress/ui/avatars", "foundation"),
    ("WordPress/ui/engagement", "engagement"),
    ("WordPress/ui/featureintroduction", "onboarding"),
    ("WordPress/ui/quickstart", "onboarding"),
    ("WordPress/ui/recommend", "engagement"),
    ("WordPress/ui/qrcodeauth", "login_auth"),
    ("WordPress/ui/deeplinks", "platform"),
    ("WordPress/ui/main", "shell"),
    ("WordPress/ui/blogging", "publishing"),
    ("WordPress/push", "push"),
    ("WordPress/workers", "background"),
    ("WordPress/viewmodel", "foundation"),
    ("WordPress/widgets", "platform"),
    ("WordPress/util", "foundation"),
    ("WordPress/usecase", "foundation"),
    ("WordPress/userflags", "foundation"),
    ("WordPress/models", "foundation"),
    ("WordPress/modules", "foundation"),
    ("WordPress/provider", "foundation"),
    ("WordPress/resolver", "foundation"),
    ("WordPress/datasets", "foundation"),
    ("WordPress/localcontentmigration", "foundation"),
    ("WordPress/application_root", "shell"),
    ("WordPress/bloggingreminders", "publishing"),
    ("WordPress/support", "support"),
    ("libs/analytics", "analytics"),
    ("libs/annotations", "foundation"),
    ("libs/networking", "transport"),
    ("libs/editor", "editor"),
    ("libs/image-editor", "media"),
]


def group_for(unit_id: str) -> str:
    for prefix, group in GROUP_RULES:
        if unit_id == prefix or unit_id.startswith(prefix + "/") or unit_id.startswith(prefix):
            # careful: WordPress alone
            if prefix == "WordPress/ui/blogging" and not (
                unit_id.startswith("WordPress/ui/blogging")
                or unit_id.startswith("WordPress/blogging")
            ):
                continue
            return group
    if unit_id == "WordPress":
        return "shell"
    if unit_id.startswith("WordPress/ui/"):
        return "ui"
    if unit_id.startswith("WordPress/"):
        return "foundation"
    if unit_id.startswith("libs/"):
        return "foundation"
    return "foundation"


def remaining_stub(unit_id: str) -> dict:
    slug = unit_id.replace("/", ".")
    short = unit_id.split("/")[-1]
    types = symbols(unit_id, 4)
    return {
        "group": group_for(unit_id),
        "inclusionRationale": (
            f"First-version inventory unit `{unit_id}`; included for SPEC-01 completeness. "
            "No dual_pass claimed without linked native_dependency_migration reports."
        ),
        "entryIds": [f"{short}.entry", f"{short}.regression"],
        "androidSymbols": types,
        "harmonyProductionCode": H_CORE,
        "behaviors": [
            beh(
                f"{slug}.primary.entry",
                f"{short}.entry",
                ["23.6 wordpressVanillaDebug install", "applicable account/state"],
                [
                    "reach Android production entry for this unit",
                    "exercise primary user-visible or system path",
                ],
                "Upstream WordPress Android behavior for this module's primary entry.",
                ["entry reachable or documented system trigger"],
                [],
            ),
            beh(
                f"{slug}.failure.recovery",
                f"{short}.regression",
                ["primary path available"],
                ["force failure/deny/offline as applicable", "recover"],
                "Failure and recovery match upstream semantics.",
                ["error surfaced", "recovery or documented hard-stop"],
                [],
            ),
            beh(
                f"{slug}.harmony.mapping",
                f"{short}.entry",
                ["shared-client Harmony build"],
                ["locate Harmony production mapping"],
                "Mapped Harmony production code exists or explicit not-mapped note.",
                ["mapping documented"],
                H_CORE,
            ),
        ],
        "evidence": [
            ev(
                f"{slug}.primary.entry",
                f"{short}-primary-unverified",
                "unverified",
                f"No dual-native evidence pack linked yet for `{unit_id}`.",
            ),
            ev(
                f"{slug}.failure.recovery",
                f"{short}-recovery-unverified",
                "unverified",
                f"Failure/recovery unverified for `{unit_id}`.",
            ),
            ev(
                f"{slug}.harmony.mapping",
                f"{short}-mapping-unverified",
                "unverified",
                f"Harmony mapping not dual-verified for `{unit_id}`.",
            ),
        ],
    }


def page_evidence() -> dict:
    pages = remaining_stub("WordPress/ui/pages")
    pages["inclusionRationale"] = (
        "PageListFragment exposes page actions and the page editor for WordPress 23.6. "
        "The private-site scenarios below isolate actions from cloud discovery and keep general coverage open."
    )
    pages["androidSymbols"] = ["PageListFragment", "PageItem.Action", "PagesViewModel", "EditPostActivity"]
    private_site = ["WordPress 23.6 with a private self-hosted site", "Account can edit pages"]
    private_discovery = "Android test APK changes private-site discovery. The scoped page action uses the original Android code."
    page_drafts = H_CORE + ["core/Content.ts", "core/Drafts.ts"]
    audits = "audits/native_dependency_migration_20261210"
    page_actions = [
        (
            "trash.restore-delete", ["Trash a draft page", "Restore it", "Trash it again and permanently delete it"],
            "The draft moves to trash, can be returned to drafts, and can be deleted permanently from trash.",
            ["Independent server reads verify each status and the final absence of the fixture"],
            "wordpress-pages-hierarchy-android-20261215-v2", "wordpress-pages-hierarchy-harmony-20261215-v1",
        ),
        (
            "parent.set-clear", ["Assign a published page a parent", "Move it back to the top level"],
            "The published page keeps its content and updates its parent relationship.",
            ["Independent server reads verify the assigned parent and then a parent ID of zero"],
            "wordpress-pages-hierarchy-android-20261215-v2", "wordpress-pages-hierarchy-harmony-20261215-v1",
        ),
        (
            "schedule.cancel-commit-publish-now", ["Cancel a proposed schedule", "Commit a future schedule", "Publish immediately"],
            "Cancel keeps the draft. Commit schedules it at the selected time. Publish now removes the schedule and publishes the page.",
            ["Server verifies the draft after cancel, future status and UTC time after commit, and published status after publish now"],
            "wordpress-page-scheduling-android-20261215-v7", "wordpress-page-scheduling-harmony-20261215-v5",
        ),
        (
            "copy.from-published-and-draft", ["Duplicate a published page and a draft page", "Edit and save a distinct copy"],
            "Duplicate opens an independent draft carrying the original title and content; saving a copy preserves the source.",
            ["Both clients open independent copies from both source states and preserve source state and content",
             "Server checks confirm saved copies carry the source content"],
            "wordpress-page-copy-android-20261215-v3", "wordpress-page-copy-harmony-20261215-v5",
        ),
        (
            "copy-link.confirmation", ["Choose Copy link on a published page", "Paste the URL into an editable field"],
            "The app copies the published page URL to the system clipboard and shows confirmation.",
            ["Both native clients display the confirmation and paste the exact URL returned by the site"],
            "wordpress-page-copy-android-20261215-v3", "wordpress-page-copy-harmony-20261215-v5",
        ),
    ]
    for suffix, actions, expected, observed, android_report, harmony_report in page_actions:
        bid = f"WordPress.ui.pages.{suffix}"
        pages["behaviors"].append(beh(bid, "pages.entry", private_site, actions, expected, observed, page_drafts))
        pages["evidence"].append(ev(
            bid, f"private-site-{suffix}", "dual_pass", " ".join(observed),
            android=[f"{audits}/{android_report}/report.json"],
            harmony=[f"{audits}/{harmony_report}/report.json"],
            limitation=private_discovery,
        ))
    return pages


def main() -> None:
    evidence = evidence_domains()
    evidence["WordPress/ui/pages"] = page_evidence()
    missing_ev = [u for u in evidence if u not in set(first_ids)]
    if missing_ev:
        raise SystemExit(f"evidence units not in first-version: {missing_ev}")

    remaining_ids = [u for u in first_ids if u not in evidence]
    remaining = {uid: remaining_stub(uid) for uid in remaining_ids}

    mock_path = "audits/native_dependency_migration_20261210/wordpress-jetpack-mock-v1/report.json"
    mock_report = json.loads((ROOT / mock_path).read_bytes())
    mock_scenarios = {
        "sharedlogin.jetpack.connection": "jetpack-connection-status-authorized.mock-v1",
        "jetpack.primary": "jetpack-connection-status-authorized.mock-v1",
        "jetpack.oauth-or-connection": "jetpack-connection-authorize.mock-v1",
        "jetpackoverlay.primary": "jetpack-connection-status-authorized.mock-v1",
        "jetpackoverlay.oauth-or-connection": "jetpack-connection-register.mock-v1",
        "jetpackplugininstall.primary": "jetpack-connection-plugins.mock-v1",
        "jetpackplugininstall.oauth-or-connection": "jetpack-connection-data-authorized.mock-v1",
    }
    if not (mock_report["passed"] and mock_report["writeReadback"] and mock_report["independentSessionReadback"]
            and set(mock_scenarios.values()) <= set(mock_report["scenarioIds"])):
        raise ValueError("WordPress Jetpack loopback report does not establish the existing mock scenarios")
    applied = set()
    for domain in (*evidence.values(), *remaining.values()):
        for row in domain["evidence"]:
            behavior = row["behaviorId"]
            if behavior not in mock_scenarios:
                continue
            row.update(ev(behavior, mock_scenarios[behavior], "mock_pass", "Jetpack loopback contract passed.",
                          limitation="Controlled HTTP harness only. Native clients and production WordPress.com remain open."))
            row.pop("blocker", None)
            row.update({"mockReports": [mock_path], "mockService": mock_report["mockService"]})
            applied.add(behavior)
    if applied != set(mock_scenarios):
        raise ValueError("A WordPress Jetpack mock scenario is no longer mapped to its source behavior")

    evidence_seed = {
        **COMMON,
        "batchId": "wordpress-236-evidence-20261214",
        "domains": evidence,
    }
    remaining_seed = {
        **COMMON,
        "batchId": "wordpress-236-remaining-20261214",
        "domains": remaining,
    }

    (HERE / "evidence-batch-20261214.json").write_text(
        json.dumps(evidence_seed, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
    (HERE / "remaining-batch-20261214.json").write_text(
        json.dumps(remaining_seed, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
    print(
        json.dumps(
            {
                "evidenceDomains": len(evidence),
                "remainingDomains": len(remaining),
                "total": len(evidence) + len(remaining),
                "expectedFirst": len(first_ids),
            },
            indent=2,
        )
    )


if __name__ == "__main__":
    main()
