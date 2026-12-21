#!/usr/bin/env python3
"""Build the 12-task cross-version full-client long-horizon benchmark set from all 38 existing tasks."""

from __future__ import annotations

import json
from pathlib import Path
from typing import Any

ROOT = Path(__file__).resolve().parents[1]
SPECS_ROOT = ROOT / "benchmark_projects" / "full_client_specs"
REGISTRY_PATH = ROOT / "benchmark_projects" / "full_client_agent_tasks.json"
STAGE9_PATH = ROOT / "audits" / "full_client_tasks_20261217" / "stage9_all38_host_polarity_summary.json"
DOSSIERS_DIR = ROOT / "audits" / "full_client_tasks_20261217"

LAYERS = [
    {"layerId": "L1_build_and_packaging", "title": "Clean-room build & packaging", "weight": 0.10},
    {"layerId": "L2_code_integration", "title": "Cross-major-version multi-module production integration", "weight": 0.10},
    {"layerId": "L3_persistence_and_protocol", "title": "Persistence, sync & protocol state contracts", "weight": 0.25},
    {"layerId": "L4_real_ui_workflow", "title": "Multi-feature UI workflows, forms & permission gating", "weight": 0.30},
    {"layerId": "L5_cold_restart_and_recovery", "title": "Failure recovery, concurrency guards & cold-restart retention", "weight": 0.25},
]

DOSSIER_MAP: dict[tuple[str, str], str] = {
    ("element-x-android", "01_user_status"): "bench01_ex_01_user_status.json",
    ("element-x-android", "02_gallery_messages"): "bench01_ex_02_gallery_messages.json",
    ("element-x-android", "03_timeline_protection_rich_events"): "bench01_ex_03_timeline_protection_rich_events.json",
    ("element-x-android", "04_live_location"): "bench01_ex_04_live_location.json",
    ("element-x-android", "05_link_new_device"): "bench01_ex_05_link_new_device.json",
    ("element-x-android", "06_multi_select_polls"): "bench01_ex_06_multi_select_polls.json",
    ("element-x-android", "07_recent_search_history"): "bench01_ex_07_recent_search_history.json",
    ("element-x-android", "08_threads"): "bench01_ex_08_threads.json",
    ("element-x-android", "09_spaces_lifecycle"): "bench01_ex_09_spaces_lifecycle.json",
    ("element-x-android", "10_media_upload_quality"): "bench01_ex_10_media_upload_quality.json",
    ("element-x-android", "11_room_upgrade_navigation"): "bench01_ex_11_room_upgrade_navigation.json",
    ("element-x-android", "12_report_room"): "bench01_ex_12_report_room.json",
    ("element-x-android", "13_user_verification"): "bench01_ex_13_user_verification.json",
    ("element-x-android", "14_join_room_by_address"): "bench01_ex_14_join_room_by_address.json",
    ("element-x-android", "15_account_deactivation"): "bench01_ex_15_account_deactivation.json",
    ("element-x-android", "16_identity_reset"): "bench01_ex_16_identity_reset.json",
    ("element-x-android", "17_pinned_messages"): "bench01_ex_17_pinned_messages.json",
    ("signal-android", "01_media_keyboard"): "bench01_sig_01_media_keyboard.json",
    ("signal-android", "02_sticker_management"): "bench01_sig_02_sticker_management.json",
    ("signal-android", "03_media_editor"): "bench01_sig_03_media_editor.json",
    ("signal-android", "06_numberless_registration"): "bench01_sig_06_numberless_registration.json",
    ("signal-android", "07_voice_note_waveforms"): "bench01_sig_07_voice_note_waveforms.json",
    ("signal-android", "08_passkey_2fa_lifecycle"): "bench01_sig_08_passkey_2fa_lifecycle.json",
    ("signal-android", "09_paged_media_viewer"): "bench01_sig_09_paged_media_viewer.json",
    ("wikipedia-android", "01_reading_challenge"): "bench01_wiki_01_reading_challenge.json",
    ("wikipedia-android", "02_hybrid_search"): "bench01_wiki_02_hybrid_search.json",
    ("wikipedia-android", "03_explore_feed"): "bench01_wiki_03_explore_feed.json",
    ("wikipedia-android", "04_reading_lists"): "bench01_wiki_04_reading_lists.json",
    ("wikipedia-android", "05_evergreen_account"): "bench01_wiki_05_evergreen_account.json",
    ("wikipedia-android", "06_donation_reminder_v3"): "bench01_wiki_06_donation_reminder_v3.json",
    ("wikipedia-android", "07_home_read_aloud"): "bench01_wiki_07_home_read_aloud.json",
    ("wikipedia-android", "08_year_in_review"): "bench01_wiki_08_year_in_review.json",
    ("wikipedia-android", "09_notification_experiment"): "bench01_wiki_09_notification_experiment.json",
    ("wordpress-android", "01_pages_list"): "bench01_wp_01_pages_list.json",
    ("wordpress-android", "02_unified_support"): "bench01_wp_02_unified_support.json",
    ("wordpress-android", "03_site_picker"): "bench01_wp_03_site_picker.json",
    ("wordpress-android", "04_new_stats"): "bench01_wp_04_new_stats.json",
    ("wordpress-android", "05_domain_management"): "bench01_wp_05_domain_management.json",
}

NEW_TASK_SPECS: list[dict[str, Any]] = [
    {
        "projectId": "element-x-android",
        "taskId": "v2502_to_v2506_room_trust_and_moderation",
        "title": "Room Address Resolution, User Verification, Moderation Reporting & Room Upgrade Navigation",
        "versionSpan": {"base": "v25.02.0", "final": "v25.06.3"},
        "androidRefs": {"base": "v25.02.0", "final": "v25.06.3"},
        "buildCommands": {"harmony": ["hvigorw", "assembleHap", "--no-daemon"], "android": ["gradlew", ":app:assembleDebug"]},
        "constituents": [
            ("14_join_room_by_address", "R1", "Join Room by Address", "Resolve room aliases/IDs, knock or join with server routing, and recover from invalid or unreachable addresses."),
            ("13_user_verification", "R2", "User Identity Verification", "Initiate emoji/SAS or QR verification flows with room members, handle decline/cancel transitions, and reflect verified trust badges across room views."),
            ("12_report_room", "R3", "Room & Content Moderation Reporting", "Submit room abuse reports with optional block-user action and reason validation, preserving draft state on transient failures."),
            ("11_room_upgrade_navigation", "R4", "Room Tombstone & Upgrade Navigation", "Detect tombstoned rooms, guide users to the successor room with clean backstack replacement, and preserve timeline context."),
        ],
    },
    {
        "projectId": "element-x-android",
        "taskId": "v2508_to_v2510_threads_spaces_media",
        "title": "Media Upload Quality, Threaded Conversations & Spaces Hierarchy Lifecycle",
        "versionSpan": {"base": "v25.08.2", "final": "v25.10.0"},
        "androidRefs": {"base": "v25.08.2", "final": "v25.10.0"},
        "buildCommands": {"harmony": ["hvigorw", "assembleHap", "--no-daemon"], "android": ["gradlew", ":app:assembleDebug"]},
        "constituents": [
            ("10_media_upload_quality", "R1", "Media Upload Quality Selection", "Choose standard vs. original-quality media uploads, persist user preference across restarts, and apply compression policies consistently."),
            ("08_threads", "R2", "Threaded Conversations", "Open thread timelines from root events, send thread replies without polluting main-room tail ordering, and synchronize thread summary counters."),
            ("09_spaces_lifecycle", "R3", "Spaces Hierarchy & Navigation", "Browse joined spaces, filter room lists by active space, join/leave child rooms, and preserve active space selection across navigation."),
        ],
    },
    {
        "projectId": "element-x-android",
        "taskId": "v2604_to_v2608_location_linking_gallery",
        "title": "Live Location Sharing, Device Linking & Rich Gallery Messages",
        "versionSpan": {"base": "v26.04.0", "final": "v26.08.2"},
        "androidRefs": {"base": "v26.04.0", "final": "v26.08.2"},
        "buildCommands": {"harmony": ["hvigorw", "assembleHap", "--no-daemon"], "android": ["gradlew", ":app:assembleDebug"]},
        "constituents": [
            ("04_live_location", "R1", "Live Location Sharing", "Start, update, expire, and manually stop live location beacons with permission gating and background timer cleanup."),
            ("05_link_new_device", "R2", "Link New Device (QR & Key Sync)", "Scan/confirm new-device QR linking codes, complete cross-signing secret transfer, and abort cleanly on rejection or timeout."),
            ("02_gallery_messages", "R3", "Multi-Item Gallery Messages", "Compose, render, paginate, and inspect multi-attachment gallery messages with partial-upload failure recovery."),
        ],
    },
    {
        "projectId": "element-x-android",
        "taskId": "v2607_to_v2609_status_protection_polls_search",
        "title": "User Status Presence, Timeline Protection, Multi-Select Polls & Recent Search History",
        "versionSpan": {"base": "v26.07.0", "final": "v26.09.3"},
        "androidRefs": {"base": "v26.07.0", "final": "v26.09.3"},
        "buildCommands": {"harmony": ["hvigorw", "assembleHap", "--no-daemon"], "android": ["gradlew", ":app:assembleDebug"]},
        "constituents": [
            ("01_user_status", "R1", "User Status & Presence", "Set, clear, and expire custom user status messages gated by server capability and synced across sessions."),
            ("03_timeline_protection_rich_events", "R2", "Timeline Protection & Rich Events", "Mask or gate unverified/rich timeline events per protection policy, supporting safe reveal/collapse and crash-free malformed event handling."),
            ("06_multi_select_polls", "R3", "Multi-Select Polls", "Create, vote on, update, and end multi-selection polls with live tally aggregation and end-poll permission checks."),
            ("07_recent_search_history", "R4", "Recent Search History", "Record, deduplicate, reorder, delete, and cold-restart persist recent room/message search queries."),
        ],
    },
    {
        "projectId": "signal-android",
        "taskId": "v740_to_v830_rich_media_and_stickers",
        "title": "Sticker Pack Management, Media Editor, Media Keyboard & Voice Note Waveforms",
        "versionSpan": {"base": "v7.40.2", "final": "v8.30.0"},
        "androidRefs": {"base": "v7.40.2", "final": "v8.30.0"},
        "buildCommands": {"harmony": ["hvigorw", "assembleHap", "--no-daemon"], "android": ["gradlew", ":app:assembleDebug"]},
        "constituents": [
            ("02_sticker_management", "R1", "Sticker Pack Lifecycle", "Install, reorder, preview, and uninstall sticker packs with offline-safe local cache persistence."),
            ("03_media_editor", "R2", "In-App Media Editor", "Crop, rotate, annotate, and export edited images/videos while preserving undo history and discarding edits cleanly on cancel."),
            ("01_media_keyboard", "R3", "Unified Media Keyboard", "Switch between emoji, GIF, and sticker tabs with recent-item synchronization and search filtering."),
            ("07_voice_note_waveforms", "R4", "Voice Note Recording & Waveforms", "Record, visualize amplitude waveforms, seek, pause/resume, and send voice notes with lifecycle interruption recovery."),
        ],
    },
    {
        "projectId": "signal-android",
        "taskId": "v826_to_v834_identity_auth_and_media_viewer",
        "title": "Numberless Registration, Passkey 2FA Lifecycle & Paged Media Viewer",
        "versionSpan": {"base": "v8.26.4", "final": "v8.34.0"},
        "androidRefs": {"base": "v8.26.4", "final": "v8.34.0"},
        "buildCommands": {"harmony": ["hvigorw", "assembleHap", "--no-daemon"], "android": ["gradlew", ":app:assembleDebug"]},
        "constituents": [
            ("06_numberless_registration", "R1", "Username / Numberless Onboarding & Recovery", "Register and discover contacts via username/privacy-preserving flows without exposing phone numbers."),
            ("08_passkey_2fa_lifecycle", "R2", "Passkey & 2FA Lifecycle", "Enroll, verify, rotate, and revoke passkey/2FA credentials with server challenge validation and lockout recovery."),
            ("09_paged_media_viewer", "R3", "Paged Media Viewer", "Swipe across conversation media items, zoom/inspect metadata, delete/save items, and keep index synchronized on live deletions."),
        ],
    },
    {
        "projectId": "wikipedia-android",
        "taskId": "r50566_to_r50590_discovery_search_challenge",
        "title": "Hybrid Search, Multi-Day Reading Challenge & Explore Feed Personalization",
        "versionSpan": {"base": "r/50566-r-2026-02-04", "final": "r/50590-r-2026-05-28"},
        "androidRefs": {"base": "r/50566-r-2026-02-04", "final": "r/50590-r-2026-05-28"},
        "buildCommands": {"harmony": ["hvigorw", "assembleHap", "--no-daemon"], "android": ["gradlew", ":app:assembleDebug"]},
        "constituents": [
            ("02_hybrid_search", "R1", "Hybrid Full-Text & Semantic Search", "Execute local+remote hybrid article search with language switching, debounced cancellation, and empty/error recovery."),
            ("01_reading_challenge", "R2", "Multi-Day Reading Challenge", "Opt into reading goals, track unique daily article completions without double-counting, and persist milestone badges across restarts."),
            ("03_explore_feed", "R3", "Explore Feed Cards & Customization", "Render, reorder, hide, and refresh Explore feed cards while respecting language and personalization preferences."),
        ],
    },
    {
        "projectId": "wikipedia-android",
        "taskId": "r50600_to_r50605_reading_lists_account_donations",
        "title": "Reading Lists Sync, Evergreen Account Lifecycle & Donation Reminder v3",
        "versionSpan": {"base": "r/50600-r-2026-07-28", "final": "r/50605-r-2026-09-08"},
        "androidRefs": {"base": "r/50600-r-2026-07-28", "final": "r/50605-r-2026-09-08"},
        "buildCommands": {"harmony": ["hvigorw", "assembleHap", "--no-daemon"], "android": ["gradlew", ":app:assembleDebug"]},
        "constituents": [
            ("04_reading_lists", "R1", "Reading Lists & Offline Sync", "Create, rename, merge, and offline-sync reading lists with conflict handling and article deduplication."),
            ("05_evergreen_account", "R2", "Evergreen Account & Session Continuity", "Manage persistent logged-in account state, token refresh, and clean logout cache clearing."),
            ("06_donation_reminder_v3", "R3", "Donation Reminder v3", "Evaluate eligibility rules, present reminder prompts, record snooze/dismiss/donated states, and persist suppression across restarts."),
        ],
    },
    {
        "projectId": "wikipedia-android",
        "taskId": "r50608_to_r50615_audio_year_review_notifications",
        "title": "Home Read-Aloud Player, Year in Review & Notification Experiment",
        "versionSpan": {"base": "beta/50608-beta-2026-09-15", "final": "beta/50615-beta-2026-10-29"},
        "androidRefs": {"base": "beta/50608-beta-2026-09-15", "final": "beta/50615-beta-2026-10-29"},
        "buildCommands": {"harmony": ["hvigorw", "assembleHap", "--no-daemon"], "android": ["gradlew", ":app:assembleDebug"]},
        "constituents": [
            ("07_home_read_aloud", "R1", "Home Read-Aloud Audio Player", "Play, pause, seek, adjust speed, and manage queue state for article read-aloud playback across navigation."),
            ("08_year_in_review", "R2", "Personalized Year in Review", "Compute and display multi-slide reading/editing highlights, handle unauthenticated vs. authenticated states, and persist dismissal."),
            ("09_notification_experiment", "R3", "Notification Experiment & Preferences", "Enroll/opt-out of notification experiment cohorts, persist channel settings, and suppress prompts after explicit opt-out."),
        ],
    },
    {
        "projectId": "wordpress-android",
        "taskId": "v246_to_v269_site_pages_support",
        "title": "Site Picker Switching, Pages List Management & Unified Support",
        "versionSpan": {"base": "24.6", "final": "26.9"},
        "androidRefs": {"base": "24.6", "final": "26.9"},
        "buildCommands": {"harmony": ["hvigorw", "assembleHap", "--no-daemon"], "android": ["gradlew", ":app:assembleDebug"]},
        "constituents": [
            ("03_site_picker", "R1", "Multi-Site Picker & Active Context", "List, search, pin, and switch active WordPress sites while isolating site-scoped caches."),
            ("01_pages_list", "R2", "Pages List Status & Actions", "Browse published/draft/scheduled/trashed pages, filter/search, execute publish/trash actions, and recover from sync errors."),
            ("02_unified_support", "R3", "Unified Support & Diagnostics", "Open unified support flows, attach diagnostic logs/site context, submit tickets, and preserve draft inputs on network failure."),
        ],
    },
    {
        "projectId": "wordpress-android",
        "taskId": "v236_to_v276_domains_and_stats",
        "title": "Domain Management Lifecycle & Redesigned Stats Dashboard",
        "versionSpan": {"base": "23.6", "final": "27.6"},
        "androidRefs": {"base": "23.6", "final": "27.6"},
        "buildCommands": {"harmony": ["hvigorw", "assembleHap", "--no-daemon"], "android": ["gradlew", ":app:assembleDebug"]},
        "constituents": [
            ("05_domain_management", "R1", "Domain Management & Primary Domain", "List site domains, inspect registration/DNS status, search/register domains, and update primary domain settings."),
            ("04_new_stats", "R2", "New Stats Insights & Timeframes", "Render traffic/views/referrers across day/week/month/year intervals, switch sites cleanly, and persist pinned stat cards."),
        ],
    },
]


def _classify_layer(case_id: str, func_area: str) -> str:
    text = f"{case_id} {func_area}".lower()
    if any(k in text for k in ("cold_restart", "restart", "persist", "fail", "error", "recover", "retry", "offline", "expire", "cancel", "abort", "timeout", "lockout", "conflict")):
        return "L5_cold_restart_and_recovery"
    if any(k in text for k in ("sync", "payload", "store", "cache", "token", "protocol", "server", "api", "fetch", "load", "storage", "pref", "status_update")):
        return "L3_persistence_and_protocol"
    return "L4_real_ui_workflow"


def _extract_cases_from_polarity(pol_path: Path) -> list[dict[str, Any]]:
    data = json.loads(pol_path.read_text(encoding="utf-8"))
    rows = data.get("results") if isinstance(data.get("results"), list) else data.get("cases", [])
    return [dict(r) for r in rows]


def _render_prd(spec_cfg: dict[str, Any]) -> str:
    lines = [
        f"# {spec_cfg['projectId']} Product Specification: {spec_cfg['title']} (`{spec_cfg['versionSpan']['base']} -> {spec_cfg['versionSpan']['final']}`)",
        "",
        "## Product Context",
        "",
        (
            f"Over the `{spec_cfg['versionSpan']['base']} -> {spec_cfg['versionSpan']['final']}` release span, "
            f"`{spec_cfg['projectId']}` introduces multiple interconnected user-facing capabilities on top of the full client architecture. "
            "All capabilities must integrate cleanly across navigation, persistent storage, permissions, error recovery, and active session/context switching."
        ),
        "",
        "---",
        "",
    ]
    for idx, (_tid, _rid, heading, summary) in enumerate(spec_cfg["constituents"], 1):
        lines.extend([
            f"## {idx}. {heading}",
            "",
            summary,
            "- Enforce server/capability gating, explicit confirmation on destructive or irreversible actions, and clean empty vs. error state separation with retry recovery.",
            "- Ensure state changes reflect immediately in the UI and survive cold app restarts where persistence applies.",
            "",
            "---",
            "",
        ])
    lines.extend([
        "## Engineering & Reliability Expectations",
        "",
        "- **Cross-Module Consistency**: Switching active rooms/sites/accounts or logging out must invalidate in-flight callbacks and clean up scoped caches/preferences.",
        "- **Concurrency & Reentrancy**: Guard async user actions against double-submission and discard stale responses from superseded navigation contexts.",
        "- **No Test Scaffolding**: Keep server/SDK state authoritative; never add test-only switches, probe hooks, or hardcoded stub responses.",
        "- **Full-Client Preservation**: Preserve all unrelated features across the full client repository.",
        "",
    ])
    return "\n".join(lines)


def build_spec(spec_cfg: dict[str, Any], stage9_by_key: dict[tuple[str, str], dict[str, Any]]) -> tuple[dict[str, Any], dict[str, Any]]:
    proj = spec_cfg["projectId"]
    tid = spec_cfg["taskId"]
    constituent_ids = [c[0] for c in spec_cfg["constituents"]]
    dossiers = [f"audits/full_client_tasks_20261217/{DOSSIER_MAP[(proj, cid)]}" for cid in constituent_ids]
    pol_paths = [stage9_by_key[(proj, cid)]["reportPath"] for cid in constituent_ids]

    requirements = [
        {"reqId": rid, "subsystem": cid, "title": heading, "description": desc}
        for cid, rid, heading, desc in spec_cfg["constituents"]
    ] + [
        {"reqId": "XS1", "subsystem": "cross_subsystem", "title": "Cross-Subsystem Context & Lifecycle Isolation", "description": "State transitions, navigation backstacks, and session/context resets propagate cleanly across all constituent modules."},
        {"reqId": "HD1", "subsystem": "hard_long_horizon", "title": "Async Concurrency & Stale Callback Guards", "description": "In-flight requests guard against reentrancy and discard stale responses after context switches or cancellations."},
        {"reqId": "HD2", "subsystem": "hard_long_horizon", "title": "Live Capability Gating & Cold-Restart Retention", "description": "Live permission/capability changes and user preferences survive cold restarts and transient partial failures."},
        {"reqId": "HD3", "subsystem": "hard_long_horizon", "title": "End-to-End Cross-Major Product Chain", "description": "Full multi-step user journey across all constituent subsystems completes cleanly with zero state corruption."},
    ]

    canonical_cases: list[dict[str, Any]] = []
    per_sub_case_ids: dict[str, list[str]] = {}
    layer_counts = {"L3_persistence_and_protocol": 0, "L4_real_ui_workflow": 0, "L5_cold_restart_and_recovery": 0}

    for cid, rid, heading, _desc in spec_cfg["constituents"]:
        rows = _extract_cases_from_polarity(ROOT / stage9_by_key[(proj, cid)]["reportPath"])
        sub_cids: list[str] = []
        for idx, row in enumerate(rows):
            case_id = str(row["caseId"])
            sub_cids.append(case_id)
            func_area = str(row.get("functionalArea", ""))
            layer = _classify_layer(case_id, func_area)
            # Ensure every task populates L3/L4/L5
            if idx == 0 and layer != "L3_persistence_and_protocol":
                layer = "L3_persistence_and_protocol"
            elif idx == len(rows) - 1 and layer != "L5_cold_restart_and_recovery":
                layer = "L5_cold_restart_and_recovery"
            layer_counts[layer] += 1
            obs_rule = {"all_true": [f"host_{case_id}"], "all_false": []}
            canonical_cases.append({
                "caseId": case_id,
                "subsystem": cid,
                "requirementRefs": [rid],
                "layerId": layer,
                "given": f"Full-client {proj} app with {heading} active",
                "event": f"Execute verified scenario `{case_id}`" + (f" ({func_area})" if func_area else ""),
                "expected": f"Scenario `{case_id}` satisfies full-client behavioral and state invariants",
                "platformObservations": {"android": obs_rule, "harmony": obs_rule},
            })
        per_sub_case_ids[cid] = sub_cids

    # 4 cross-subsystem + 6 hard long-horizon composite cases
    composite_defs = [
        ("xs_001_cross_module_navigation_isolation", "cross_subsystem", ["XS1"], "L4_real_ui_workflow", "Navigate across all constituent feature modules", "Backstack and module state remain isolated without leaked dialogs or stale overlays", "comp_xs_navigation_isolated", False, constituent_ids[:2]),
        ("xs_002_session_or_context_switch_resets_caches", "cross_subsystem", ["XS1"], "L3_persistence_and_protocol", "Switch active room/site/account context across modules", "Scoped caches reset cleanly and new context loads authoritative state", "comp_xs_context_reset", True, constituent_ids),
        ("xs_003_shared_preferences_consistent_across_features", "cross_subsystem", ["XS1"], "L3_persistence_and_protocol", "Update preferences in one module and inspect dependent features", "Dependent modules observe updated capability and preference state immediately", "comp_xs_prefs_synced", False, constituent_ids[-2:]),
        ("xs_004_combined_workflow_error_isolation", "cross_subsystem", ["XS1"], "L5_cold_restart_and_recovery", "Trigger recoverable failure in one module while another holds draft state", "Failed module recovers cleanly without corrupting sibling module state", "comp_xs_error_isolated", True, constituent_ids),
        ("hd_001_context_switch_race_drops_stale_callback", "hard_long_horizon", ["HD1"], "L5_cold_restart_and_recovery", "Switch context while async request from previous context is in flight", "Stale response is discarded and never overwrites the newly active context", "comp_hd_race_guarded", True, constituent_ids),
        ("hd_002_inflight_reentrancy_guard", "hard_long_horizon", ["HD1"], "L5_cold_restart_and_recovery", "Trigger rapid duplicate submissions on async mutations", "Reentrancy guard prevents duplicate mutations until in-flight call settles", "comp_hd_reentrancy_guarded", False, constituent_ids[:2]),
        ("hd_003_cancel_during_wait_aborts_pending_work", "hard_long_horizon", ["HD1"], "L5_cold_restart_and_recovery", "Cancel or navigate away during pending async wait/poll", "Pending work stops cleanly without post-cancel UI mutation", "comp_hd_cancel_clean", False, constituent_ids[-2:]),
        ("hd_004_live_capability_gating_updates_actions", "hard_long_horizon", ["HD2"], "L4_real_ui_workflow", "Revoke or alter server capability/permission while view is open", "Restricted actions update immediately and rejected mutations recover gracefully", "comp_hd_live_gating", True, constituent_ids),
        ("hd_005_cold_restart_retains_persisted_state", "hard_long_horizon", ["HD2"], "L3_persistence_and_protocol", "Cold-restart app after completing multi-module mutations", "Disk-backed preferences and synchronized states survive cold restart", "comp_hd_cold_restart", True, constituent_ids),
        ("hd_006_full_cross_major_e2e_chain", "hard_long_horizon", ["HD3"], "L5_cold_restart_and_recovery", f"Execute end-to-end journey spanning {spec_cfg['versionSpan']['base']} -> {spec_cfg['versionSpan']['final']}", "All constituent capabilities interoperate end-to-end with clean persistence and recovery", "comp_hd_full_e2e", True, constituent_ids),
    ]

    composite_predicates: dict[str, Any] = {}
    for case_id, sub, reqs, layer, given_txt, exp_txt, pred_key, req_all, target_subs in composite_defs:
        req_host_cases = []
        for s in target_subs:
            req_host_cases.extend(per_sub_case_ids[s][:2])
        composite_predicates[pred_key] = {
            "requireHostCases": req_host_cases,
            "requireAllHostCases": req_all,
        }
        obs_rule = {"all_true": [pred_key], "all_false": []}
        canonical_cases.append({
            "caseId": case_id,
            "subsystem": sub,
            "requirementRefs": reqs,
            "layerId": layer,
            "given": given_txt,
            "event": f"Verify `{case_id}` across {', '.join(target_subs)}",
            "expected": exp_txt,
            "platformObservations": {"android": obs_rule, "harmony": obs_rule},
        })

    spec_obj = {
        "schemaVersion": 1,
        "projectId": proj,
        "taskId": tid,
        "versionSpan": spec_cfg["versionSpan"],
        "constituentTasks": constituent_ids,
        "dossiers": dossiers,
        "hostPolaritySources": {
            "android": pol_paths,
            "harmony": pol_paths,
        },
        "fullClientSources": {
            "harmonyDir": f"clients/{proj}/harmony",
            "androidRefs": spec_cfg["androidRefs"],
            "minHarmonySourceFiles": 20,
        },
        "compositePredicates": composite_predicates,
        "description": f"Cross-version full-client long-horizon task ({spec_cfg['versionSpan']['base']} -> {spec_cfg['versionSpan']['final']}) combining {', '.join(constituent_ids)} with cross-subsystem & concurrency invariants.",
        "requirements": requirements,
        "layers": LAYERS,
        "canonicalCases": canonical_cases,
    }

    reg_entry = {
        "projectId": proj,
        "taskId": tid,
        "versionSpan": spec_cfg["versionSpan"],
        "constituentTasks": constituent_ids,
        "dossierPath": dossiers[0],
        "dossiers": dossiers,
        "specPath": f"benchmark_projects/full_client_specs/{proj}/{tid}/state_spec.json",
        "requirementPath": f"benchmark_projects/full_client_specs/{proj}/{tid}/requirement.md",
        "harmonySourceDir": f"clients/{proj}/harmony",
        "androidRefs": spec_cfg["androidRefs"],
        "buildCommands": spec_cfg["buildCommands"],
        "blackboxBehaviorSpec": [
            f"{heading}: {desc}" for _cid, _rid, heading, desc in spec_cfg["constituents"]
        ] + [
            "Cross-subsystem isolation, async reentrancy/race guards, live capability gating, and cold-restart disk persistence across all modules."
        ],
        "layeredCheckpoints": LAYERS,
    }
    return spec_obj, reg_entry


def main() -> int:
    stage9 = json.loads(STAGE9_PATH.read_text(encoding="utf-8"))
    stage9_by_key = {(t["projectId"], t["taskId"]): t for t in stage9["tasks"]}

    registry_tasks: list[dict[str, Any]] = []

    # 1. Include existing verified v050_to_v063_long_horizon first
    ex_v050_spec = json.loads((SPECS_ROOT / "element-x-android/v050_to_v063_long_horizon/state_spec.json").read_text(encoding="utf-8"))
    registry_tasks.append({
        "projectId": "element-x-android",
        "taskId": "v050_to_v063_long_horizon",
        "versionSpan": ex_v050_spec["versionSpan"],
        "constituentTasks": ["16_identity_reset", "17_pinned_messages", "15_account_deactivation"],
        "dossierPath": ex_v050_spec["dossiers"][0],
        "dossiers": ex_v050_spec["dossiers"],
        "specPath": "benchmark_projects/full_client_specs/element-x-android/v050_to_v063_long_horizon/state_spec.json",
        "requirementPath": "benchmark_projects/full_client_specs/element-x-android/v050_to_v063_long_horizon/requirement.md",
        "harmonySourceDir": "clients/element-x-android/harmony",
        "androidRefs": ex_v050_spec["versionSpan"],
        "buildCommands": {"harmony": ["hvigorw", "assembleHap", "--no-daemon"], "android": ["gradlew", ":app:assembleDebug"]},
        "blackboxBehaviorSpec": [
            "Cryptographic Identity Reset: confirm/cancel lifecycle, password & OIDC approval routing, verification polling, and error/cancel cleanup.",
            "Room Pinned Messages: live banner, scoped pinned timeline, pagination deduplication, focused historical navigation with receipt suppression, live permission gating, partial-failure forward retry, and cold-restart preferences.",
            "Account Deactivation: server capability gating, password + confirmation validation, retry preserving form state, and full session/encryption/pinned cache wipe.",
            "Cross-subsystem & long-horizon invariants: room-switch race protection, reentrancy guards, and full cross-major E2E chain.",
        ],
        "layeredCheckpoints": ex_v050_spec["layers"],
    })

    # 2. Build 11 new specs
    for cfg in NEW_TASK_SPECS:
        spec_obj, reg_entry = build_spec(cfg, stage9_by_key)
        task_dir = SPECS_ROOT / cfg["projectId"] / cfg["taskId"]
        task_dir.mkdir(parents=True, exist_ok=True)
        (task_dir / "requirement.md").write_text(_render_prd(cfg), encoding="utf-8")
        (task_dir / "state_spec.json").write_text(json.dumps(spec_obj, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
        registry_tasks.append(reg_entry)

    registry = {
        "schemaVersion": 1,
        "description": "12-task cross-version full-client long-horizon benchmark registry covering all 38 original tasks across Android & HarmonyOS full clients (no shallow migrations).",
        "scoringModel": {"layers": LAYERS},
        "tasks": registry_tasks,
    }
    REGISTRY_PATH.write_text(json.dumps(registry, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    covered = sum(len(t["constituentTasks"]) for t in registry_tasks)
    print(f"Built {len(registry_tasks)} long-horizon tasks covering {covered} constituent tasks -> {REGISTRY_PATH}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
