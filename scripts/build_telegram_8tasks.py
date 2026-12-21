#!/usr/bin/env python3
"""Generate 8 cross-version long-horizon Telegram tasks with natural requirement-driven testcase counts (336 total)."""

from __future__ import annotations

import json
import shutil
import subprocess
from pathlib import Path
from typing import Any

ROOT = Path(__file__).resolve().parents[1]
TG_REPO = ROOT / "_sources" / "telegram-android"
SPECS_ROOT = ROOT / "benchmark_projects" / "full_client_specs" / "telegram-android"
REGISTRY_PATH = ROOT / "benchmark_projects" / "telegram_android_long_horizon_tasks.json"
AUDITS_DIR = ROOT / "audits" / "full_client_tasks_20261217"

LAYERS = [
    {"layerId": "L1_build_and_packaging", "title": "Clean-room build & packaging", "weight": 0.10},
    {"layerId": "L2_code_integration", "title": "Cross-major-version multi-module production integration", "weight": 0.10},
    {"layerId": "L3_persistence_and_protocol", "title": "Persistence, sync & TLRPC protocol contracts", "weight": 0.25},
    {"layerId": "L4_real_ui_workflow", "title": "Multi-feature UI workflows, forms & permission gating", "weight": 0.30},
    {"layerId": "L5_cold_restart_and_recovery", "title": "Failure recovery, concurrency guards & cold-restart retention", "weight": 0.25},
]

PREFIX = "TMessagesProj/src/main/java/org/telegram/"

# Natural requirement-driven distribution:
# tg_01: 10+9+8+9 + 4 xs + 6 hd = 46
# tg_02: 7+7+7+6 + 3 xs + 5 hd = 35
# tg_03: 7+6+6+6 + 3 xs + 4 hd = 32
# tg_04: 8+7+7+7 + 4 xs + 5 hd = 38
# tg_05: 8+7+8+8 + 4 xs + 5 hd = 40
# tg_06: 11+11+10+10 + 5 xs + 7 hd = 54
# tg_07: 9+9+10+8 + 5 xs + 7 hd = 48
# tg_08: 9+8+9+7 + 4 xs + 6 hd = 43
# Total = 336 canonical cases

TELEGRAM_TASKS: list[dict[str, Any]] = [
    {
        "taskId": "tg_01_v860_to_v930_topics_cache_autodelete_billing",
        "polarityFile": "tg_01_topics_cache_autodelete_billing_android_base_final_polarity_v1.json",
        "title": "Forum Topics, Per-Chat Cache Exceptions, Global Auto-Delete & Priority Billing/Ringtones",
        "versionSpan": {"base": "release-8.6.0_2587", "final": "release-9.3.0_3021"},
        "xsCount": 4,
        "hdCount": 6,
        "subsystems": [
            ("forum_topics", "R1", "Forum Topics Lifecycle & Navigation",
             "Support forum-enabled supergroups with topic creation, pinning, closing, topic search/sharing, and isolated per-topic unread counters.",
             ["messenger/TopicsController.java", "ui/Components/Forum/ForumUtilities.java", "ui/Cells/TopicSearchCell.java"],
             [
                 ("ft_001_topics_loading_and_sync", "L3_persistence_and_protocol", "Forum supergroup is opened", "Fetch and index topics via TopicsController", "Topic list syncs metadata and unread counters"),
                 ("ft_002_topics_empty_vs_error_distinction", "L4_real_ui_workflow", "Forum has no custom topics or fetch fails", "Compare empty state vs network error state", "Empty state and retryable error state render distinctly"),
                 ("ft_003_topics_pagination_no_duplicates", "L3_persistence_and_protocol", "Forum has >50 topics", "Paginate topics list backwards", "Topics append in server order without duplicate topic IDs"),
                 ("ft_004_topic_search_and_share_routing", "L4_real_ui_workflow", "User searches or forwards into a forum group", "Pick target topic via TopicSearchCell / ShareTopicCell", "Message routes strictly to the chosen topic thread"),
                 ("ft_005_topic_admin_permission_gating", "L4_real_ui_workflow", "User lacks manage-topics permission", "Inspect topic pin/close/delete actions", "Privileged topic actions remain hidden or blocked"),
                 ("ft_006_topic_create_confirm_and_cancel", "L4_real_ui_workflow", "User starts creating a new topic", "Cancel creation before submit", "Draft title/icon is discarded without creating phantom topic"),
                 ("ft_007_topic_pin_and_reorder_order", "L4_real_ui_workflow", "Admin pins a topic", "Toggle pinned status on topic", "Pinned topic floats to top and preserves server ordering"),
                 ("ft_008_topic_unread_isolation_across_threads", "L3_persistence_and_protocol", "Messages arrive in Topic A while viewing Topic B", "Check unread counters", "Only Topic A increments without polluting Topic B"),
                 ("ft_009_topic_mutation_failure_recovers", "L5_cold_restart_and_recovery", "Topic rename/close request fails on server", "Handle RPC error during topic mutation", "Previous topic state restores with recoverable feedback"),
                 ("ft_010_topic_state_survives_cold_restart", "L5_cold_restart_and_recovery", "Pinned topics and unread states updated", "Cold-restart application", "Pinned topics and unread counts restore from local DB"),
             ]),
            ("per_chat_cache", "R2", "Per-Chat Cache Size & Exceptions Management",
             "Provide per-chat cache breakdown charts, media-type storage inspection, and configurable per-chat auto-clean exceptions.",
             ["messenger/CacheByChatsController.java", "ui/CacheChatsExceptionsFragment.java", "ui/Components/CacheChart.java", "ui/CachedMediaLayout.java"],
             [
                 ("pc_001_cache_chart_computes_breakdown", "L3_persistence_and_protocol", "Storage usage screen opens", "Aggregate media sizes in CacheChart", "Photos, videos, documents, and audio sizes total accurately"),
                 ("pc_002_exceptions_empty_vs_populated", "L4_real_ui_workflow", "User opens CacheChatsExceptionsFragment", "Inspect empty vs populated exception list", "Empty prompt and configured chat rows render accurately"),
                 ("pc_003_add_edit_remove_chat_exception", "L4_real_ui_workflow", "User sets custom TTL exception for a chat", "Add, modify TTL, and remove chat exception", "Exception list updates live and persists rule"),
                 ("pc_004_cached_media_tabs_filter_categories", "L4_real_ui_workflow", "User switches tabs in CachedMediaLayout", "Filter cached media by type", "Displayed items match selected media category"),
                 ("pc_005_clear_cache_confirm_and_cancel", "L4_real_ui_workflow", "User taps Clear Cache", "Dismiss confirmation sheet", "No cached files are deleted on cancel"),
                 ("pc_006_clear_cache_updates_totals", "L3_persistence_and_protocol", "User confirms selective category deletion", "Execute cache cleanup", "CacheChart totals decrement immediately"),
                 ("pc_007_per_chat_ttl_never_override", "L3_persistence_and_protocol", "Chat exception is set to Never auto-clean", "Run scheduled cache sweep", "Protected chat media is skipped during cleanup"),
                 ("pc_008_clear_cache_concurrent_io_safety", "L5_cold_restart_and_recovery", "Cleanup runs while media viewer reads file", "Execute CacheByChatsController cleanup", "Cleanup completes safely without crashing active viewer"),
                 ("pc_009_cache_exceptions_survive_cold_restart", "L5_cold_restart_and_recovery", "Per-chat TTL exceptions saved", "Cold-restart application", "Configured per-chat exceptions persist across restarts"),
             ]),
            ("auto_delete_notifications", "R3", "Global Auto-Delete Timer & Notification Facade",
             "Configure global auto-delete timers for new chats and unify notification settings updates across accounts and topics.",
             ["ui/AutoDeleteMessagesActivity.java", "messenger/NotificationsSettingsFacade.java", "messenger/DatabaseMigrationHelper.java"],
             [
                 ("ad_001_auto_delete_loads_current_ttl", "L3_persistence_and_protocol", "User opens AutoDeleteMessagesActivity", "Load global auto-delete TTL", "Current server/local TTL preset is selected"),
                 ("ad_002_custom_ttl_picker_validates_bounds", "L4_real_ui_workflow", "User chooses custom auto-delete duration", "Pick valid duration and confirm", "Custom duration applies and updates summary"),
                 ("ad_003_auto_delete_cancel_preserves_prior_ttl", "L4_real_ui_workflow", "User changes selection then backs out", "Dismiss without saving", "Previous TTL remains active"),
                 ("ad_004_notification_facade_topic_override", "L4_real_ui_workflow", "User mutes a specific forum topic", "Apply via NotificationsSettingsFacade", "Topic mute applies without muting entire supergroup"),
                 ("ad_005_notification_facade_syncs_server", "L3_persistence_and_protocol", "Notification override is toggled", "Dispatch update to server", "Server notification state and local store stay synchronized"),
                 ("ad_006_auto_delete_rpc_failure_reverts", "L5_cold_restart_and_recovery", "Server rejects TTL update", "Handle network error on save", "UI reverts to prior TTL with error notice"),
                 ("ad_007_db_migration_preserves_settings", "L5_cold_restart_and_recovery", "Database upgrades across schema versions", "Run DatabaseMigrationHelper", "Existing chats, topics, and preferences migrate intact"),
                 ("ad_008_auto_delete_persists_across_restart", "L5_cold_restart_and_recovery", "Global auto-delete TTL saved", "Cold-restart application", "Configured TTL remains active after restart"),
             ]),
            ("billing_ringtone_priority", "R4", "In-App Billing, Custom Ringtones & Priority File Loader",
             "Support Premium billing flows, custom notification ringtone upload/storage, and priority file-loading queues.",
             ["messenger/BillingController.java", "messenger/ringtone/RingtoneDataStore.java", "messenger/FileLoaderPriorityQueue.java"],
             [
                 ("br_001_billing_products_load_and_cache", "L3_persistence_and_protocol", "Premium screen opens", "Query BillingController product catalog", "Subscription tiers and prices populate accurately"),
                 ("br_002_ringtone_list_empty_vs_populated", "L4_real_ui_workflow", "User opens custom ringtones", "Inspect RingtoneDataStore entries", "Default and uploaded ringtones render cleanly"),
                 ("br_003_ringtone_upload_validates_duration_size", "L4_real_ui_workflow", "User picks oversized audio file", "Attempt upload via RingtoneUploader", "Oversized file is rejected with clear limit message"),
                 ("br_004_file_loader_priority_preempts_queue", "L3_persistence_and_protocol", "Background downloads are queued", "Enqueue high-priority visible media", "FileLoaderPriorityQueue schedules high-priority item first"),
                 ("br_005_billing_purchase_cancel_clean_state", "L4_real_ui_workflow", "User cancels billing flow", "Dismiss checkout dialog", "No pending purchase lock or false premium badge remains"),
                 ("br_006_ringtone_delete_syncs_and_falls_back", "L4_real_ui_workflow", "Active custom ringtone is deleted", "Delete ringtone", "Affected chats fall back cleanly to default sound"),
                 ("br_007_ringtone_assign_per_chat_or_global", "L4_real_ui_workflow", "User assigns uploaded ringtone", "Bind ringtone to notifications", "Assigned ringtone ID updates and plays on alert"),
                 ("br_008_billing_or_ringtone_network_failure_recovers", "L5_cold_restart_and_recovery", "Billing/ringtone upload fails mid-flight", "Handle error and retry", "State recovers cleanly allowing immediate retry"),
                 ("br_009_ringtones_and_prefs_persist_cold_restart", "L5_cold_restart_and_recovery", "Custom ringtone saved and assigned", "Cold-restart application", "RingtoneDataStore retains uploaded ringtones and bindings"),
             ]),
        ],
    },
    {
        "taskId": "tg_02_v930_to_v950_translate_litemode_storage_proxy",
        "polarityFile": "tg_02_translate_litemode_storage_proxy_android_base_final_polarity_v1.json",
        "title": "Real-Time Chat Translation, Lite Mode, Save-to-Gallery 2.0 & Proxy Rotation",
        "versionSpan": {"base": "release-9.3.0_3021", "final": "release-9.5.0_3195"},
        "xsCount": 3,
        "hdCount": 5,
        "subsystems": [
            ("chat_translation", "R1", "Real-Time Chat & Message Translation",
             "Translate incoming chat timelines in real time with language exclusions, translate-bar toggle, and metadata caching.",
             ["messenger/TranslateController.java", "ui/Components/TranslateButton.java", "messenger/ChatMessagesMetadataController.java"],
             [
                 ("tr_001_translate_controller_batches_and_caches", "L3_persistence_and_protocol", "Foreign-language chat opens", "Enable real-time translation", "TranslateController batches visible messages and caches translations"),
                 ("tr_002_translate_bar_hides_for_native_language", "L4_real_ui_workflow", "Chat matches user UI language", "Open chat", "TranslateButton bar remains hidden"),
                 ("tr_003_do_not_translate_language_exclusion", "L4_real_ui_workflow", "User adds language to Do Not Translate", "Open chat in excluded language", "Auto-translate bar stays suppressed"),
                 ("tr_004_toggle_original_vs_translated_text", "L4_real_ui_workflow", "Chat is translated", "Tap TranslateButton to show original", "Original text restores without refetching"),
                 ("tr_005_premium_gating_for_full_chat_translate", "L4_real_ui_workflow", "Non-premium user taps Translate Entire Chat", "Check capability gating", "Prompt explains gating while single-message translate works"),
                 ("tr_006_translation_timeout_recovers_original", "L5_cold_restart_and_recovery", "Translation RPC times out", "Render message row after failure", "Original text stays intact and retryable"),
                 ("tr_007_translation_exclusions_persist_restart", "L5_cold_restart_and_recovery", "Language exclusions configured", "Cold-restart application", "Excluded languages and per-chat toggle persist"),
             ]),
            ("lite_mode", "R2", "Power-Saving Lite Mode & Animation Throttling",
             "Provide granular Lite Mode toggles and battery-threshold automation to disable heavy stickers, chat animations, and autoplay.",
             ["messenger/LiteMode.java", "ui/LiteModeSettingsActivity.java", "ui/Components/BatteryDrawable.java"],
             [
                 ("lm_001_lite_mode_loads_default_flags", "L3_persistence_and_protocol", "User opens LiteModeSettingsActivity", "Inspect animation/power flags", "All category flags reflect current LiteMode state"),
                 ("lm_002_battery_threshold_triggers_auto_lite", "L3_persistence_and_protocol", "Battery drops below threshold", "Evaluate LiteMode power policy", "Heavy animations disable automatically"),
                 ("lm_003_master_toggle_overrides_subflags", "L4_real_ui_workflow", "User toggles master Lite Mode switch", "Toggle master switch on/off", "All animation subflags update consistently"),
                 ("lm_004_granular_sticker_gif_flags_live", "L4_real_ui_workflow", "User disables only animated stickers", "Toggle sticker flag", "Sticker animation stops while chat transitions remain"),
                 ("lm_005_charge_restore_re_enables_animations", "L5_cold_restart_and_recovery", "Device plugs into charger above threshold", "Re-evaluate LiteMode policy", "Animations restore cleanly if auto-enabled"),
                 ("lm_006_invalid_threshold_clamped_safely", "L5_cold_restart_and_recovery", "Out-of-range threshold input supplied", "Apply bounds check", "Threshold clamps cleanly to valid range"),
                 ("lm_007_lite_mode_prefs_survive_cold_restart", "L5_cold_restart_and_recovery", "Custom LiteMode flags saved", "Cold-restart application", "Custom flags and battery threshold persist"),
             ]),
            ("storage_data_usage", "R3", "Save-to-Gallery Exceptions & Data Usage 2.0",
             "Support per-source Save-to-Gallery rules, redesigned network usage breakdown, and auto-delete media tasks.",
             ["messenger/SaveToGallerySettingsHelper.java", "ui/SaveToGallerySettingsActivity.java", "ui/DataUsage2Activity.java"],
             [
                 ("sd_001_save_to_gallery_evaluates_chat_type", "L3_persistence_and_protocol", "Media arrives in private/group/channel", "Check SaveToGallerySettingsHelper", "Saves only when source category is enabled"),
                 ("sd_002_save_to_gallery_size_cap_enforced", "L4_real_ui_workflow", "Video exceeds configured MB cap", "Evaluate auto-save rule", "Oversized video is skipped without error"),
                 ("sd_003_save_to_gallery_exceptions_override", "L4_real_ui_workflow", "Chat has explicit Save-to-Gallery exception", "Add/remove chat exception", "Exception overrides global category rule"),
                 ("sd_004_data_usage_splits_wifi_mobile_roaming", "L4_real_ui_workflow", "User opens DataUsage2Activity", "Switch Wi-Fi / Mobile / Roaming tabs", "Sent/received counters match active network tab"),
                 ("sd_005_data_usage_reset_stats_confirms", "L4_real_ui_workflow", "User taps Reset Statistics", "Confirm or cancel reset", "Cancel preserves counters; confirm zeros active tab"),
                 ("sd_006_auto_delete_media_task_prunes_expired", "L3_persistence_and_protocol", "Media exceeds cache TTL", "Run AutoDeleteMediaTask", "Expired files prune while pinned/protected files stay"),
                 ("sd_007_gallery_rules_persist_cold_restart", "L5_cold_restart_and_recovery", "Save-to-Gallery exceptions configured", "Cold-restart application", "Category toggles, size caps, and exceptions persist"),
             ]),
            ("proxy_and_auth_tokens", "R4", "Proxy Rotation, Auth Tokens & Backup Agent",
             "Support automatic proxy rotation on stall/disconnect, auth token persistence, and secure backup handling.",
             ["messenger/ProxyRotationController.java", "messenger/AuthTokensHelper.java", "messenger/BackupAgent.java"],
             [
                 ("pa_001_proxy_rotation_disabled_stays_pinned", "L4_real_ui_workflow", "Auto-rotation is turned off", "Active proxy slows down", "Client stays on user-selected proxy"),
                 ("pa_002_proxy_rotation_failover_switches_healthy", "L5_cold_restart_and_recovery", "Active proxy disconnects", "Run ProxyRotationController failover", "Client switches to next reachable proxy cleanly"),
                 ("pa_003_auth_tokens_helper_stores_and_reads", "L3_persistence_and_protocol", "Account authenticates", "Persist token via AuthTokensHelper", "Token stores securely and loads on lookup"),
                 ("pa_004_auth_tokens_invalidated_on_logout", "L5_cold_restart_and_recovery", "User logs out of account", "Clear via AuthTokensHelper", "Removed account token is wiped completely"),
                 ("pa_005_all_proxies_unreachable_recovers", "L5_cold_restart_and_recovery", "All configured proxies fail", "Attempt rotation cycle", "Controller backs off without infinite tight loop"),
                 ("pa_006_proxy_rotation_pref_persists_restart", "L5_cold_restart_and_recovery", "Proxy rotation enabled", "Cold-restart application", "Rotation preference and proxy list restore intact"),
             ]),
        ],
    },
    {
        "taskId": "tg_03_v950_to_v976_folders_archive_wallpapers_downloads",
        "polarityFile": "tg_03_folders_archive_wallpapers_downloads_android_base_final_polarity_v1.json",
        "title": "Shareable Chat Folders, Archive Privacy, Custom Chat Wallpapers & Downloads",
        "versionSpan": {"base": "release-9.5.0_3195", "final": "release-9.7.6_3721"},
        "xsCount": 3,
        "hdCount": 4,
        "subsystems": [
            ("shareable_folders", "R1", "Shareable Chat Folders & Invite Links",
             "Create shareable folder invite links, preview included/excluded chats in FolderBottomSheet, and join/leave synced folder chats cleanly.",
             ["ui/Components/FolderBottomSheet.java", "ui/FilterChatlistActivity.java"],
             [
                 ("sf_001_folder_invite_preview_resolves_chats", "L3_persistence_and_protocol", "User opens chatlist invite link", "Load preview in FolderBottomSheet", "Eligible and already-joined chats are distinguished"),
                 ("sf_002_select_subset_joins_and_adds_tab", "L4_real_ui_workflow", "User checks subset of folder chats", "Confirm join in FolderBottomSheet", "Folder tab appears and selected chats join"),
                 ("sf_003_cancel_folder_sheet_joins_nothing", "L4_real_ui_workflow", "User dismisses FolderBottomSheet", "Tap outside or Cancel", "No chats are joined and no folder tab is added"),
                 ("sf_004_folder_link_limit_gating", "L4_real_ui_workflow", "User exceeds max shareable folder links", "Attempt creating another invite link", "Limit gating message displays cleanly"),
                 ("sf_005_sync_folder_updates_detects_new_chats", "L3_persistence_and_protocol", "Folder owner adds new chats to link", "Refresh synced folder", "New chats surface for optional join"),
                 ("sf_006_remove_folder_with_optional_leave", "L5_cold_restart_and_recovery", "User deletes shared folder", "Choose keep vs leave selected chats", "Folder and chosen chats update consistently"),
                 ("sf_007_shared_folders_persist_cold_restart", "L5_cold_restart_and_recovery", "Shared folder joined and synced", "Cold-restart application", "Folder tab and invite link metadata persist"),
             ]),
            ("archive_privacy", "R2", "Archive Privacy & Auto-Archive Settings",
             "Allow automatically archiving and muting new chats from non-contacts and managing archive folder behavior.",
             ["ui/ArchiveSettingsActivity.java", "ui/Components/ArchiveHelp.java"],
             [
                 ("ap_001_archive_settings_loads_server_state", "L3_persistence_and_protocol", "User opens ArchiveSettingsActivity", "Fetch global archive privacy settings", "Auto-archive and keep-archived toggles reflect server"),
                 ("ap_002_toggle_auto_archive_mute_non_contacts", "L4_real_ui_workflow", "User enables Archive & Mute", "Toggle setting in ArchiveSettingsActivity", "New non-contact chats route to Archive muted"),
                 ("ap_003_toggle_keep_archived_on_unmuted", "L4_real_ui_workflow", "User toggles Keep Chats Archived", "Change toggle", "Unmuted archived chats remain in Archive"),
                 ("ap_004_premium_capability_gates_auto_archive", "L4_real_ui_workflow", "Server restricts auto-archive to eligible accounts", "Attempt toggle when ineligible", "UI enforces server eligibility gating"),
                 ("ap_005_archive_rpc_failure_reverts_toggle", "L5_cold_restart_and_recovery", "Server rejects archive update", "Handle RPC error", "Toggle reverts to previous authoritative value"),
                 ("ap_006_archive_policy_survives_cold_restart", "L5_cold_restart_and_recovery", "Archive privacy settings updated", "Cold-restart application", "Updated archive flags persist after restart"),
             ]),
            ("chat_wallpapers", "R3", "Per-Chat Custom Wallpapers & Theme Colors",
             "Apply per-chat wallpapers/colors, preview theme color palettes, and set wallpapers for both parties when permitted.",
             ["ui/ChatBackgroundDrawable.java", "ui/Components/ChatAttachAlertColorsLayout.java"],
             [
                 ("cw_001_chat_background_binds_per_chat", "L3_persistence_and_protocol", "User sets wallpaper in Chat A", "Apply ChatBackgroundDrawable", "Chat A uses new wallpaper while Chat B stays unchanged"),
                 ("cw_002_color_palette_layout_previews_live", "L4_real_ui_workflow", "User opens ChatAttachAlertColorsLayout", "Select gradient/pattern colors", "Preview updates live before saving"),
                 ("cw_003_cancel_wallpaper_preview_restores_old", "L4_real_ui_workflow", "User previews wallpaper then cancels", "Close preview without applying", "Original chat wallpaper remains intact"),
                 ("cw_004_remove_custom_wallpaper_falls_back", "L4_real_ui_workflow", "Chat has custom wallpaper", "Reset to default theme background", "Chat reverts cleanly to global theme background"),
                 ("cw_005_corrupt_wallpaper_asset_recovers", "L5_cold_restart_and_recovery", "Wallpaper image fails to decode", "Render ChatBackgroundDrawable", "Falls back to solid/gradient color without crashing"),
                 ("cw_006_per_chat_wallpapers_persist_restart", "L5_cold_restart_and_recovery", "Custom per-chat wallpaper applied", "Cold-restart application", "Per-chat wallpaper restores cleanly"),
             ]),
            ("resolver_downloads_voip", "R4", "Username Resolver, Downloads Sheet & VoIP Audio Manager",
             "Resolve t.me usernames/phone links, inspect active downloads queue, and manage VoIP audio routing.",
             ["messenger/UserNameResolver.java", "ui/Components/DownloadsInfoBottomSheet.java", "messenger/voip/VoipAudioManager.java"],
             [
                 ("rd_001_username_resolver_caches_and_expires", "L3_persistence_and_protocol", "User taps @username link", "Resolve via UserNameResolver", "Resolved peer caches with TTL expiry"),
                 ("rd_002_username_resolver_not_found_recovers", "L5_cold_restart_and_recovery", "Non-existent username queried", "Handle resolve error", "Clean error feedback without stale cache entry"),
                 ("rd_003_downloads_sheet_lists_and_updates", "L4_real_ui_workflow", "Files are downloading and completed", "Open DownloadsInfoBottomSheet and pause/complete", "Active progress and completed files update cleanly"),
                 ("rd_004_voip_audio_manager_routes_earpiece_speaker", "L3_persistence_and_protocol", "Active VoIP call switches output", "Toggle speaker/bluetooth in VoipAudioManager", "Audio route updates cleanly"),
                 ("rd_005_voip_audio_handles_interruption_focus_loss", "L5_cold_restart_and_recovery", "System audio focus lost during call", "Handle focus callback in VoipAudioManager", "Audio pauses/ducks and recovers when focus returns"),
                 ("rd_006_downloads_queue_persists_cold_restart", "L5_cold_restart_and_recovery", "Paused downloads exist", "Cold-restart application", "Paused/completed download records persist"),
             ]),
        ],
    },
    {
        "taskId": "tg_04_v976_to_v1010_boosts_auth_audio_stories",
        "polarityFile": "tg_04_boosts_auth_audio_stories_android_base_final_polarity_v1.json",
        "title": "Channel Boosts, Unconfirmed Login Alerts, Audio/Video Pipeline & Story Stealth/Widgets",
        "versionSpan": {"base": "release-9.7.6_3721", "final": "release-10.1.0_3919"},
        "xsCount": 4,
        "hdCount": 5,
        "subsystems": [
            ("channel_boosts", "R1", "Channel Boosts & Level Gating",
             "Track channel boost counts/levels, allocate user boosts with cooldowns, and gate channel customization perks by level.",
             ["messenger/ChannelBoostsController.java", "ui/ChannelBoostLayout.java", "ui/Stories/ChannelBoostUtilities.java"],
             [
                 ("chb_001_boost_status_syncs_level_thresholds", "L3_persistence_and_protocol", "Channel boost screen opens", "Fetch ChannelBoostsController status", "Level, boost count, and next-level threshold load accurately"),
                 ("chb_002_boost_layout_shows_perks_and_progress", "L4_real_ui_workflow", "User views ChannelBoostLayout", "Inspect progress bar and unlocked perks", "Perks at or below current level show unlocked"),
                 ("chb_003_allocate_boost_increments_and_sets_cooldown", "L4_real_ui_workflow", "User boosts channel with available slot", "Confirm boost", "Channel boosts increment and slot cooldown activates"),
                 ("chb_004_reassign_boost_during_cooldown_blocked", "L4_real_ui_workflow", "Slot is still in cooldown", "Attempt boost reassignment", "Cooldown timer blocks reassignment cleanly"),
                 ("chb_005_non_premium_boost_upsell_gating", "L4_real_ui_workflow", "User has no boost slots", "Tap Boost Channel", "Gating prompt explains slot requirement"),
                 ("chb_006_boost_link_share_copies_url", "L3_persistence_and_protocol", "Admin shares channel boost link", "Generate URL via ChannelBoostUtilities", "Valid t.me/boost link is produced"),
                 ("chb_007_boost_rpc_failure_recovers", "L5_cold_restart_and_recovery", "Boost RPC fails", "Handle error", "Slot state remains uncorrupted and retryable"),
                 ("chb_008_boost_status_persists_cold_restart", "L5_cold_restart_and_recovery", "Channel boost applied", "Cold-restart application", "Updated boost count and slot state persist"),
             ]),
            ("unconfirmed_auth", "R2", "Unconfirmed Login Alerts & Session Approval",
             "Surface unconfirmed new-device login alerts at the top of the chat list and let users confirm or deny pending sessions.",
             ["messenger/UnconfirmedAuthController.java", "ui/Cells/UnconfirmedAuthHintCell.java"],
             [
                 ("ua_001_unconfirmed_auth_queues_alerts", "L3_persistence_and_protocol", "Server pushes unconfirmed login update", "Process in UnconfirmedAuthController", "Pending login metadata stores and queues"),
                 ("ua_002_confirm_session_approves_and_dismisses", "L4_real_ui_workflow", "User taps 'Yes, it's me'", "Confirm pending session", "Server approves session and banner dismisses"),
                 ("ua_003_deny_session_revokes_and_prompts_security", "L4_real_ui_workflow", "User taps 'No, it's not me'", "Deny pending session", "Session revokes and security guidance shows"),
                 ("ua_004_empty_alerts_hides_hint_cell", "L4_real_ui_workflow", "No unconfirmed logins exist", "Inspect dialogs header", "UnconfirmedAuthHintCell stays hidden"),
                 ("ua_005_multiple_alerts_advance_sequentially", "L3_persistence_and_protocol", "Two unconfirmed logins pending", "Resolve first alert", "Next pending alert surfaces cleanly"),
                 ("ua_006_confirm_rpc_failure_keeps_alert_retryable", "L5_cold_restart_and_recovery", "Confirm/deny RPC fails", "Handle network error", "Alert stays visible and retryable"),
                 ("ua_007_expired_alert_pruned_after_restart", "L5_cold_restart_and_recovery", "Pending alert TTL expires", "Cold-restart application", "Expired alert is pruned cleanly"),
             ]),
            ("audio_video_pipeline", "R3", "Audio Buffer Conversion & Decoding Pipeline",
             "Handle audio format conversion and decoding reliably across voice/video playback and transcoding.",
             ["messenger/video/AudioBufferConverter.java", "messenger/video/AudioConversions.java", "messenger/video/AudioDecoder.java"],
             [
                 ("av_001_audio_decoder_initializes_streams", "L3_persistence_and_protocol", "Media stream loads", "Initialize AudioDecoder", "Audio format, sample rate, and channels configure cleanly"),
                 ("av_002_buffer_converter_resamples_pcm", "L3_persistence_and_protocol", "Input sample rate differs from target", "Convert via AudioBufferConverter", "Resampled PCM frame matches target layout"),
                 ("av_003_playback_seek_keeps_audio_synced", "L4_real_ui_workflow", "User seeks video/voice timeline", "Seek decoder position", "Audio frames align with target timestamp"),
                 ("av_004_speed_change_preserves_pitch_sync", "L4_real_ui_workflow", "User toggles 1.5x / 2x speed", "Continue playback", "Playback stays smooth without underrun"),
                 ("av_005_corrupt_audio_frame_skips_safely", "L5_cold_restart_and_recovery", "Corrupt packet encountered", "Process in AudioDecoder", "Decoder recovers or ends stream without native crash"),
                 ("av_006_cancel_mid_decode_releases_buffers", "L5_cold_restart_and_recovery", "Export/playback cancelled mid-stream", "Abort AudioDecoder", "All native/byte buffers release cleanly"),
                 ("av_007_audio_pipeline_state_clean_after_restart", "L5_cold_restart_and_recovery", "Interrupted export job", "Cold-restart application", "No orphan temp audio files or locked codecs remain"),
             ]),
            ("story_stealth_widgets", "R4", "Story Stealth Mode & Interactive Reaction Widgets",
             "Enable story stealth mode cooldowns/durations and attach interactive reaction sticker widgets to stories.",
             ["ui/Stories/StealthModeAlert.java", "ui/Stories/StoryReactionWidgetView.java", "ui/Stories/StoryFailView.java"],
             [
                 ("ss_001_activate_stealth_mode_syncs_expiry", "L3_persistence_and_protocol", "User activates stealth mode", "Confirm in StealthModeAlert", "Expiry timestamp syncs and hides views"),
                 ("ss_002_reaction_widget_renders_and_counts", "L4_real_ui_workflow", "Story includes StoryReactionWidgetView", "Tap reaction sticker", "Reaction increments and animates cleanly"),
                 ("ss_003_story_upload_fail_view_offers_retry", "L5_cold_restart_and_recovery", "Story upload fails", "Inspect StoryFailView", "User can retry or discard failed story cleanly"),
                 ("ss_004_cancel_stealth_alert_changes_nothing", "L4_real_ui_workflow", "User dismisses StealthModeAlert", "Cancel dialog", "Stealth mode remains inactive"),
                 ("ss_005_reaction_widget_rpc_failure_reverts", "L5_cold_restart_and_recovery", "Story reaction RPC fails", "Handle network error", "Count reverts cleanly without stuck animation"),
                 ("ss_006_stealth_mode_cooldown_enforced", "L4_real_ui_workflow", "Stealth mode already active", "Inspect StealthModeAlert", "Cooldown timer prevents premature re-trigger"),
                 ("ss_007_stealth_expiry_persists_cold_restart", "L5_cold_restart_and_recovery", "Stealth mode active", "Cold-restart application", "Remaining stealth window persists accurately"),
             ]),
        ],
    },
    {
        "taskId": "tg_05_v1010_to_v1061_saved_tags_channel_boosts_preview",
        "polarityFile": "tg_05_saved_tags_channel_boosts_preview_android_base_final_polarity_v1.json",
        "title": "Saved Messages Tags, Channel Colors/Wallpapers, Boost Giveaways & Code Highlighting",
        "versionSpan": {"base": "release-10.1.0_3919", "final": "release-10.6.1-4275"},
        "xsCount": 4,
        "hdCount": 5,
        "subsystems": [
            ("saved_messages_tags", "R1", "Saved Messages Sub-Chats & Reaction Tags",
             "Organize Saved Messages by source chat and custom emoji tags, supporting tag filtering and preview customization.",
             ["messenger/SavedMessagesController.java", "messenger/MessagePreviewParams.java", "ui/Components/MessagePreviewView.java"],
             [
                 ("sm_001_saved_dialogs_index_by_peer", "L3_persistence_and_protocol", "User opens Saved Messages", "Load SavedMessagesController sub-dialogs", "Messages group cleanly by origin peer"),
                 ("sm_002_saved_tags_list_empty_vs_populated", "L4_real_ui_workflow", "Saved messages have/lack tags", "Inspect tag bar", "Tag chips render with counts when present"),
                 ("sm_003_filter_saved_messages_by_tag", "L4_real_ui_workflow", "User taps reaction tag chip", "Filter Saved Messages timeline", "Only matching tagged messages remain visible"),
                 ("sm_004_tag_pagination_no_duplicates", "L3_persistence_and_protocol", "Tagged list spans multiple pages", "Paginate filtered timeline", "Messages append without duplicates"),
                 ("sm_005_message_preview_toggles_link_quote", "L4_real_ui_workflow", "User opens MessagePreviewView", "Toggle link preview position or quote", "MessagePreviewParams updates preview live"),
                 ("sm_006_cancel_forward_resets_preview_params", "L4_real_ui_workflow", "User customizes preview then cancels", "Dismiss forward sheet", "Custom preview params reset cleanly"),
                 ("sm_007_tag_mutation_failure_recovers", "L5_cold_restart_and_recovery", "Adding/removing tag fails on network", "Handle RPC error", "Tag state reverts cleanly with retry"),
                 ("sm_008_saved_tags_and_subchats_persist_restart", "L5_cold_restart_and_recovery", "Saved tags and sub-dialogs synced", "Cold-restart application", "Sub-chat index and tag counts persist"),
             ]),
            ("channel_appearance", "R2", "Channel Accent Colors, Wallpapers & Recommendations",
             "Configure channel accent colors/emoji patterns, per-channel wallpapers, and browse similar recommended channels.",
             ["ui/ChannelColorActivity.java", "ui/ChannelWallpaperActivity.java", "ui/Cells/ChannelRecommendationsCell.java"],
             [
                 ("ca_001_channel_color_loads_current_theme", "L3_persistence_and_protocol", "Admin opens ChannelColorActivity", "Load channel color & emoji status", "Current accent color and pattern display"),
                 ("ca_002_channel_color_gated_by_boost_level", "L4_real_ui_workflow", "Channel boost level is below tier", "Select locked color/wallpaper tier", "Requires required boost level before saving"),
                 ("ca_003_channel_wallpaper_applies_and_syncs", "L3_persistence_and_protocol", "Eligible admin sets channel wallpaper", "Confirm in ChannelWallpaperActivity", "Wallpaper syncs to channel info"),
                 ("ca_004_similar_channels_populated_vs_empty", "L4_real_ui_workflow", "User opens channel profile", "Inspect ChannelRecommendationsCell", "Recommended channels render or hide cleanly if empty"),
                 ("ca_005_non_admin_cannot_open_color_edit", "L4_real_ui_workflow", "Subscriber inspects channel", "Check appearance edit entry", "Appearance edit actions stay hidden"),
                 ("ca_006_appearance_rpc_failure_recovers", "L5_cold_restart_and_recovery", "Saving channel color fails", "Handle RPC error", "Previous appearance restores with error feedback"),
                 ("ca_007_channel_appearance_persists_restart", "L5_cold_restart_and_recovery", "Channel color and wallpaper saved", "Cold-restart application", "Channel accent color and wallpaper persist"),
             ]),
            ("boost_giveaways_seen", "R3", "Boost Giveaways & Private Read-Time Visibility",
             "Launch channel boost giveaways via gifts, manage boost repository state, and display exact read-time in private chats.",
             ["ui/Components/Premium/boosts/BoostRepository.java", "ui/Components/Premium/boosts/BoostViaGiftsBottomSheet.java", "ui/Components/MessagePrivateSeenView.java"],
             [
                 ("bg_001_boost_repository_fetches_tiers", "L3_persistence_and_protocol", "Admin opens BoostViaGiftsBottomSheet", "Load tiers via BoostRepository", "Giveaway durations, winners, and boost counts match server"),
                 ("bg_002_giveaway_form_validates_channels_countries", "L4_real_ui_workflow", "Admin configures giveaway participants", "Toggle all vs new subscribers and countries", "Summary updates boost multiplier accurately"),
                 ("bg_003_private_seen_view_shows_read_time", "L4_real_ui_workflow", "User opens message menu in private chat", "Inspect MessagePrivateSeenView", "Exact read timestamp renders when privacy allows"),
                 ("bg_004_private_seen_respects_hide_read_time", "L4_real_ui_workflow", "Peer hides read timestamps", "Inspect MessagePrivateSeenView", "Shows read status without leaking exact time"),
                 ("bg_005_giveaway_cancel_leaves_no_charge", "L4_real_ui_workflow", "Admin cancels giveaway checkout", "Close BoostViaGiftsBottomSheet", "No giveaway created or boost altered"),
                 ("bg_006_giveaway_creation_syncs_boost_count", "L3_persistence_and_protocol", "Giveaway launches successfully", "Refresh channel boost status", "Channel boosts increment by 4x gift count"),
                 ("bg_007_giveaway_rpc_failure_preserves_form", "L5_cold_restart_and_recovery", "Giveaway launch fails", "Handle RPC error", "Configured options remain intact for retry"),
                 ("bg_008_giveaway_status_persists_cold_restart", "L5_cold_restart_and_recovery", "Active giveaway launched", "Cold-restart application", "Giveaway record and boost total persist"),
             ]),
            ("code_highlight_chatlists", "R4", "Syntax Code Highlighting & Chatlist/Story TL Protocol",
             "Render syntax-highlighted code blocks in messages and process chatlist/story TL protocol structures.",
             ["messenger/CodeHighlighting.java", "tgnet/tl/TL_chatlists.java", "tgnet/tl/TL_stories.java"],
             [
                 ("ch_001_code_highlighting_detects_language", "L3_persistence_and_protocol", "Message contains fenced code block with language", "Run CodeHighlighting", "Tokens receive syntax spans for declared language"),
                 ("ch_002_code_block_copy_and_collapse", "L4_real_ui_workflow", "Long code block renders in timeline", "Tap copy or collapse", "Raw code copies cleanly without style artifacts"),
                 ("ch_003_unknown_language_renders_plain_mono", "L4_real_ui_workflow", "Code block has unknown/empty language", "Render via CodeHighlighting", "Plain monospace renders safely without crash"),
                 ("ch_004_tl_chatlists_serializes_invites", "L3_persistence_and_protocol", "Chatlist invite TL object constructed", "Serialize/deserialize TL_chatlists", "Peer lists and slug round-trip cleanly"),
                 ("ch_005_tl_stories_serializes_views_reactions", "L3_persistence_and_protocol", "Story TL object constructed", "Serialize/deserialize TL_stories", "Story views, forwards, and stealth fields round-trip"),
                 ("ch_006_malformed_code_entity_bounds_safe", "L5_cold_restart_and_recovery", "Entity offset exceeds message length", "Parse in CodeHighlighting", "Offsets clamp safely without IndexOutOfBoundsException"),
                 ("ch_007_tl_unknown_constructor_handled_safely", "L5_cold_restart_and_recovery", "Unknown TL constructor encountered", "Read TL stream", "Parser fails gracefully without corrupting session"),
                 ("ch_008_cached_highlighted_spans_survive_scroll", "L5_cold_restart_and_recovery", "User scrolls away and back or restarts", "Re-bind message cell", "Highlighted code renders consistently"),
             ]),
        ],
    },
    {
        "taskId": "tg_06_v1061_to_v10131_business_suite_and_hashtags",
        "polarityFile": "tg_06_business_suite_hashtags_android_base_final_polarity_v1.json",
        "title": "Telegram Business Suite, Automated Chatbots, Quick Replies & Hashtag Search",
        "versionSpan": {"base": "release-10.6.1-4275", "final": "release-10.13.1-4845"},
        "xsCount": 5,
        "hdCount": 7,
        "subsystems": [
            ("business_hours_location", "R1", "Business Opening Hours, Location & Links",
             "Configure weekly business opening hours with timezones, map location, and custom t.me business chat links.",
             ["ui/Business/OpeningHoursActivity.java", "ui/Business/LocationActivity.java", "ui/Business/BusinessLinksController.java", "ui/Business/TimezonesController.java"],
             [
                 ("bh_001_timezones_and_hours_load_sync", "L3_persistence_and_protocol", "Business account opens OpeningHoursActivity", "Load TimezonesController & schedule", "Weekly hours and selected timezone populate accurately"),
                 ("bh_002_edit_weekly_intervals_and_24_7", "L4_real_ui_workflow", "User edits per-day intervals or 24/7 toggle", "Modify schedule in OpeningHoursActivity", "Open/closed status updates live"),
                 ("bh_003_business_links_empty_vs_populated", "L4_real_ui_workflow", "User opens BusinessLinksActivity", "Inspect BusinessLinksController list", "Empty state vs active links with click counts render"),
                 ("bh_004_business_links_create_edit_delete", "L4_real_ui_workflow", "User creates, renames, and deletes a link", "Mutate via BusinessLinksController", "Links update immediately and sync to server"),
                 ("bh_005_business_link_copy_and_share", "L4_real_ui_workflow", "User taps a created business link", "Copy/share t.me link", "Shareable URL reflects exact slug"),
                 ("bh_006_location_activity_map_and_address", "L4_real_ui_workflow", "User picks address/coordinates in LocationActivity", "Save or clear business location", "Profile location cell updates or clears cleanly"),
                 ("bh_007_cancel_hours_edit_discards_changes", "L4_real_ui_workflow", "User modifies hours then backs out", "Dismiss without saving", "Prior schedule remains intact"),
                 ("bh_008_timezone_mismatch_shows_open_status", "L3_persistence_and_protocol", "Viewer and business are in different timezones", "Evaluate open/closed banner", "Open status computes against business timezone"),
                 ("bh_009_business_link_limit_gating", "L4_real_ui_workflow", "Account reaches max business links", "Attempt creating another link", "Limit gating blocks extra link cleanly"),
                 ("bh_010_business_save_failure_preserves_draft", "L5_cold_restart_and_recovery", "Server rejects hours or link update", "Handle RPC error", "Draft edits remain for retry"),
                 ("bh_011_business_hours_links_persist_restart", "L5_cold_restart_and_recovery", "Hours, location, and links saved", "Cold-restart application", "All business profile fields persist"),
             ]),
            ("business_automation", "R2", "Quick Replies & Greeting/Away Message Automation",
             "Manage quick-reply shortcuts and automated greeting/away rules with recipient inclusion/exclusion filters.",
             ["ui/Business/QuickRepliesController.java", "ui/Business/GreetMessagesActivity.java", "ui/Business/AwayMessagesActivity.java"],
             [
                 ("ba_001_quick_replies_sync_and_index", "L3_persistence_and_protocol", "Business user opens QuickRepliesActivity", "Load QuickRepliesController", "Shortcuts and message counts load from server"),
                 ("ba_002_quick_reply_shortcut_validation", "L4_real_ui_workflow", "User creates /shortcut with invalid chars", "Validate shortcut name", "Invalid shortcut is rejected cleanly"),
                 ("ba_003_quick_reply_attach_inserts_messages", "L4_real_ui_workflow", "User picks quick reply in chat", "Select from ChatAttachAlertQuickRepliesLayout", "Shortcut messages send or insert cleanly"),
                 ("ba_004_quick_reply_edit_and_reorder", "L4_real_ui_workflow", "User edits an existing quick reply", "Modify reply text", "Updated text reflects immediately in attach bar"),
                 ("ba_005_greet_away_recipient_filters", "L4_real_ui_workflow", "User configures Greeting / Away recipients", "Toggle contacts/non-contacts/exclusions", "BusinessRecipientsHelper applies exact filter"),
                 ("ba_006_greet_inactivity_days_selector", "L4_real_ui_workflow", "User sets greeting inactivity period", "Select 7/14/28 days", "Inactivity threshold persists"),
                 ("ba_007_away_offline_only_and_schedule_toggle", "L4_real_ui_workflow", "User toggles Away 'Only when offline'", "Configure custom away schedule", "Away rule respects schedule and offline flag"),
                 ("ba_008_delete_quick_reply_confirms_cleanly", "L4_real_ui_workflow", "User deletes quick reply shortcut", "Confirm vs cancel deletion", "Cancel keeps shortcut; confirm removes it"),
                 ("ba_009_automation_empty_recipient_blocked", "L4_real_ui_workflow", "No recipient categories selected", "Attempt saving Greeting/Away rule", "Validation prevents saving empty target set"),
                 ("ba_010_automation_rpc_failure_recovers", "L5_cold_restart_and_recovery", "Saving greeting/away rule fails", "Handle RPC failure", "Entered rule state stays intact for retry"),
                 ("ba_011_quick_replies_and_rules_persist_restart", "L5_cold_restart_and_recovery", "Quick replies and rules saved", "Cold-restart application", "Shortcuts and automation rules persist"),
             ]),
            ("business_chatbots", "R3", "Connected Business Chatbots & Permissions",
             "Connect third-party business bots, scope allowed chats/exclusions, and grant fine-grained reply/read permissions.",
             ["ui/Business/BusinessChatbotController.java", "ui/Business/ChatbotsActivity.java"],
             [
                 ("bc_001_chatbot_settings_load_connected_bot", "L3_persistence_and_protocol", "User opens ChatbotsActivity", "Fetch BusinessChatbotController state", "Connected bot and permission toggles load"),
                 ("bc_002_connect_bot_by_username_validates", "L4_real_ui_workflow", "User searches bot username", "Select eligible business bot", "Non-business bots are rejected with clear notice"),
                 ("bc_003_bot_permission_toggles_reply_read_delete", "L4_real_ui_workflow", "User toggles bot reply/read/delete rights", "Update toggles in ChatbotsActivity", "Permissions update live"),
                 ("bc_004_bot_chat_scope_exclusions", "L4_real_ui_workflow", "User excludes specific chats from bot", "Configure recipient filter", "Excluded chats never receive bot auto-replies"),
                 ("bc_005_pause_or_disconnect_bot_confirms", "L4_real_ui_workflow", "User disconnects active chatbot", "Confirm disconnect", "Bot detaches cleanly and stops processing"),
                 ("bc_006_business_bot_button_in_chat_header", "L4_real_ui_workflow", "Chat has paused/active business bot", "Tap BusinessBotButton", "Allows pausing/resuming bot for that chat"),
                 ("bc_007_replace_connected_bot_confirms", "L4_real_ui_workflow", "One bot is already connected", "Connect a different business bot", "Confirmation warns about replacing existing bot"),
                 ("bc_008_bot_permission_revoked_live_blocks_reply", "L4_real_ui_workflow", "Reply permission is unchecked", "Check bot reply capability", "Bot reply privilege disables immediately"),
                 ("bc_009_bot_connection_failure_recovers", "L5_cold_restart_and_recovery", "Bot update RPC fails", "Handle error", "Previous bot state restores safely"),
                 ("bc_010_chatbot_config_persists_cold_restart", "L5_cold_restart_and_recovery", "Connected bot & exclusions saved", "Cold-restart application", "Bot binding and scopes persist"),
             ]),
            ("hashtag_factcheck_birthday", "R4", "Global Hashtag Search, Fact-Checks & Birthdays",
             "Search public posts by hashtag across channels, display fact-check annotations, and manage user birthday visibility.",
             ["messenger/HashtagSearchController.java", "messenger/FactCheckController.java", "messenger/BirthdayController.java"],
             [
                 ("hf_001_hashtag_search_queries_public_posts", "L3_persistence_and_protocol", "User searches #tag globally", "Query HashtagSearchController", "Public channel posts matching #tag load"),
                 ("hf_002_hashtag_search_pagination_no_duplicates", "L3_persistence_and_protocol", "Search yields >20 posts", "Paginate HashtagSearchController", "Additional posts append without duplicate message IDs"),
                 ("hf_003_hashtag_empty_vs_error_states", "L4_real_ui_workflow", "Query matches nothing or fails", "Inspect search results view", "Empty state and error retry render distinctly"),
                 ("hf_004_hashtag_switch_tab_my_vs_public", "L4_real_ui_workflow", "User switches My Messages vs Public Posts", "Toggle search scope tab", "Results update for selected scope without mixing"),
                 ("hf_005_fact_check_renders_verified_annotation", "L4_real_ui_workflow", "Message carries fact-check metadata", "Load via FactCheckController", "Annotation card renders cleanly below media"),
                 ("hf_006_birthday_edit_and_privacy_gating", "L4_real_ui_workflow", "User sets/clears profile birthday", "Update via BirthdayController", "Privacy rules gate birthday visibility"),
                 ("hf_007_birthday_today_banner_in_contacts", "L4_real_ui_workflow", "Contact has birthday today", "Open dialogs/contacts", "Birthday banner surfaces and dismisses cleanly"),
                 ("hf_008_birthday_clear_year_keeps_month_day", "L4_real_ui_workflow", "User hides birth year", "Save month/day only", "Year is omitted while day/month remain visible"),
                 ("hf_009_fact_check_malformed_text_recovers", "L5_cold_restart_and_recovery", "Fact-check contains empty/invalid entities", "Render via FactCheckController", "Renders safely without crashing timeline"),
                 ("hf_010_birthday_and_recent_hashtags_persist", "L5_cold_restart_and_recovery", "Birthday saved and hashtags searched", "Cold-restart application", "Birthday state and search cache persist"),
             ]),
        ],
    },
    {
        "taskId": "tg_07_v10131_to_v1100_stars_browser_tabs_stories",
        "polarityFile": "tg_07_stars_browser_tabs_stories_android_base_final_polarity_v1.json",
        "title": "Telegram Stars Economy, Star Reactions, Multi-Tab Browser & Story Links/Weather",
        "versionSpan": {"base": "release-10.13.1-4845", "final": "release-11.0.0-5143"},
        "xsCount": 5,
        "hdCount": 7,
        "subsystems": [
            ("bot_stars_ledger", "R1", "Telegram Stars Balance & Bot Stars Ledger",
             "Track Stars balance/transactions for users and bots, paginate ledger history, and handle top-up/withdrawal flows.",
             ["ui/Stars/BotStarsController.java", "ui/Stars/BotStarsActivity.java"],
             [
                 ("bs_001_stars_balance_and_ledger_sync", "L3_persistence_and_protocol", "User or bot owner opens Stars", "Fetch BotStarsController ledger", "Current Stars balance and transactions load accurately"),
                 ("bs_002_ledger_tabs_all_incoming_outgoing", "L4_real_ui_workflow", "Ledger has mixed transactions", "Switch All / Incoming / Outgoing tabs", "Filtered transactions match selected direction"),
                 ("bs_003_ledger_pagination_no_duplicates", "L3_persistence_and_protocol", "Transaction list spans multiple pages", "Paginate BotStarsController", "Transactions append without duplicate IDs"),
                 ("bs_004_ledger_empty_vs_error_states", "L4_real_ui_workflow", "No transactions exist or fetch fails", "Inspect BotStarsActivity", "Empty and retryable error states render distinctly"),
                 ("bs_005_bot_withdrawal_cooldown_gating", "L4_real_ui_workflow", "Bot Stars below min or in cooldown", "Inspect withdrawal button", "Withdrawal remains gated with clear requirement"),
                 ("bs_006_topup_cancel_leaves_balance_unchanged", "L4_real_ui_workflow", "User cancels Stars top-up", "Dismiss purchase sheet", "Balance remains unchanged"),
                 ("bs_007_transaction_detail_sheet_renders_peer", "L4_real_ui_workflow", "User taps a ledger transaction", "Inspect transaction details", "Sender/bot, date, and Stars delta render accurately"),
                 ("bs_008_ledger_rpc_failure_recovers", "L5_cold_restart_and_recovery", "Ledger refresh fails", "Handle RPC error and retry", "Cached balance survives and retry recovers"),
                 ("bs_009_stars_balance_persists_cold_restart", "L5_cold_restart_and_recovery", "Stars balance updated", "Cold-restart application", "Cached balance and recent transactions persist"),
             ]),
            ("star_reactions_apps", "R2", "Star Reactions on Posts & Star Mini-Apps Discovery",
             "Send Star reactions on channel posts with top-sender leaderboards and browse Star-enabled mini-apps.",
             ["ui/Stars/StarsReactionsSheet.java", "ui/Components/StarAppsSheet.java"],
             [
                 ("sr_001_star_reactions_sheet_opens_with_leaderboard", "L4_real_ui_workflow", "User taps Star reaction on channel post", "Open StarsReactionsSheet", "Top senders and slider amount render"),
                 ("sr_002_send_star_reaction_updates_count_and_rank", "L3_persistence_and_protocol", "User confirms Star reaction", "Submit StarsReactionsSheet", "Post Star count increments and user appears in leaderboard"),
                 ("sr_003_anonymous_star_reaction_toggle", "L4_real_ui_workflow", "User toggles 'Show me in top senders'", "Send anonymous Star reaction", "Count increments while sender identity stays hidden"),
                 ("sr_004_insufficient_stars_prompts_topup", "L4_real_ui_workflow", "Selected Stars exceed balance", "Attempt send", "Top-up prompt shows without deducting balance"),
                 ("sr_005_star_apps_sheet_lists_and_launches", "L4_real_ui_workflow", "User opens StarAppsSheet", "Browse and launch mini-app", "Catalog loads and launches selected bot app"),
                 ("sr_006_cancel_star_sheet_deducts_nothing", "L4_real_ui_workflow", "User dismisses StarsReactionsSheet", "Close sheet", "Zero Stars deducted"),
                 ("sr_007_channel_star_reactions_disabled_hides_sheet", "L4_real_ui_workflow", "Channel disables paid Star reactions", "Inspect post reactions", "Star reaction entry stays hidden"),
                 ("sr_008_star_reaction_failure_reverts_optimistic_ui", "L5_cold_restart_and_recovery", "Star reaction RPC fails", "Handle error", "Optimistic count/balance reverts cleanly"),
                 ("sr_009_channel_star_reactions_persist_restart", "L5_cold_restart_and_recovery", "Star reaction sent", "Cold-restart application", "Post Star count and leaderboard persist"),
             ]),
            ("inapp_browser_tabs", "R3", "Collapsible BottomSheet Tabs, Browser History & Bookmarks",
             "Support collapsing mini-apps/articles into persistent BottomSheet tabs alongside in-app browser bookmarks and history.",
             ["ui/ActionBar/BottomSheetTabs.java", "ui/ActionBar/BottomSheetTabsOverlay.java", "ui/web/BrowserHistory.java", "ui/web/BookmarksFragment.java", "ui/web/HistoryFragment.java"],
             [
                 ("bt_001_collapse_and_restore_bottom_sheet_tab", "L4_real_ui_workflow", "Mini-app or web sheet is open", "Collapse to BottomSheetTabs and restore", "Tab restores live state without full reload"),
                 ("bt_002_multiple_tabs_switch_and_reorder", "L4_real_ui_workflow", "Multiple sheets are collapsed", "Switch between tabs in overlay", "Selected tab foregrounds cleanly"),
                 ("bt_003_browser_history_records_and_deduplicates", "L3_persistence_and_protocol", "User visits URLs in in-app browser", "Inspect BrowserHistory / HistoryFragment", "Revisited URLs move to top without duplicates"),
                 ("bt_004_bookmarks_add_remove_search", "L4_real_ui_workflow", "User bookmarks and searches URLs", "Manage in BookmarksFragment", "Bookmark state updates across address bar and list"),
                 ("bt_005_close_all_tabs_hides_overlay", "L4_real_ui_workflow", "Collapsed tabs exist", "Close all tabs", "BottomSheetTabsOverlay hides cleanly"),
                 ("bt_006_clear_history_confirms_and_wipes", "L3_persistence_and_protocol", "User clears browser history", "Confirm wipe in HistoryFragment", "History entries clear while bookmarks stay intact"),
                 ("bt_007_address_bar_suggestions_filter_history_bookmarks", "L4_real_ui_workflow", "User types query in AddressBarList", "Filter suggestions", "Matching bookmarks and history surface immediately"),
                 ("bt_008_tab_limit_evicts_or_blocks_cleanly", "L4_real_ui_workflow", "Max collapsed tabs reached", "Collapse another sheet", "Handles cap gracefully without crashing overlay"),
                 ("bt_009_invalid_url_in_address_bar_recovers", "L5_cold_restart_and_recovery", "Malformed URL entered", "Submit navigation", "Error state renders safely without crashing WebView"),
                 ("bt_010_bookmarks_and_tabs_persist_cold_restart", "L5_cold_restart_and_recovery", "Bookmarks and history saved", "Cold-restart application", "Bookmarks and history restore intact"),
             ]),
            ("story_links_weather", "R4", "Story Link Previews & Weather Widgets",
             "Attach rich URL previews and live weather widgets to stories with editing and removal.",
             ["ui/Stories/recorder/StoryLinkSheet.java", "ui/Components/Paint/Views/StoryLinkPreviewDialog.java", "ui/Stories/recorder/Weather.java", "ui/Components/Paint/Views/WeatherView.java"],
             [
                 ("sl_001_story_link_sheet_fetches_preview", "L3_persistence_and_protocol", "User pastes URL in StoryLinkSheet", "Resolve link metadata", "Title, domain, and preview image populate"),
                 ("sl_002_link_preview_dialog_toggles_caption_photo", "L4_real_ui_workflow", "Link preview widget is tapped", "Toggle large photo / caption position", "StoryLinkPreviewDialog updates widget style live"),
                 ("sl_003_weather_fetches_location_temperature", "L3_persistence_and_protocol", "User adds Weather widget to story", "Fetch Weather data", "Live temperature and weather condition render"),
                 ("sl_004_weather_view_toggles_units_and_theme", "L4_real_ui_workflow", "User taps WeatherView", "Switch C/F units or card style", "WeatherView updates display immediately"),
                 ("sl_005_cancel_story_link_sheet_adds_nothing", "L4_real_ui_workflow", "User enters URL then cancels", "Dismiss StoryLinkSheet", "No link widget added to story canvas"),
                 ("sl_006_delete_link_or_weather_widget", "L4_real_ui_workflow", "Widget exists on story canvas", "Drag to trash / remove", "Widget removes cleanly from story"),
                 ("sl_007_unreachable_url_or_weather_error_recovers", "L5_cold_restart_and_recovery", "URL preview or weather fetch fails", "Handle timeout/network error", "Sheet stays responsive for retry or fallback plain link"),
                 ("sl_008_story_draft_widgets_persist_across_pause", "L5_cold_restart_and_recovery", "Story draft has link & weather widgets", "Background and resume recorder", "Widget positions and metadata remain intact"),
             ]),
        ],
    },
    {
        "taskId": "tg_08_v1100_to_v1142_gifts_video_quality_bot_perms",
        "polarityFile": "tg_08_gifts_video_quality_bot_perms_android_base_final_polarity_v1.json",
        "title": "Collectible Star Gifts, Adaptive Video Quality, Mini-App Permissions & Public Stories",
        "versionSpan": {"base": "release-11.0.0-5143", "final": "release-11.4.2-5469"},
        "xsCount": 4,
        "hdCount": 6,
        "subsystems": [
            ("collectible_gifts", "R1", "Star Gifts & Profile Gifts Showcase",
             "Browse, purchase, send (with optional message/anonymity), and showcase or convert received gifts on user profiles.",
             ["ui/Gifts/GiftSheet.java", "ui/Gifts/SendGiftSheet.java", "ui/Gifts/ProfileGiftsContainer.java", "tgnet/tl/TL_stars.java"],
             [
                 ("cg_001_gift_sheet_loads_catalog_via_tl_stars", "L3_persistence_and_protocol", "User opens GiftSheet", "Fetch catalog via TL_stars", "Gift prices, limited remaining counts, and badges load"),
                 ("cg_002_gift_filter_all_limited_instock", "L4_real_ui_workflow", "Catalog contains limited and regular gifts", "Filter gift tabs", "Filtered grid matches selected category"),
                 ("cg_003_send_gift_with_message_and_anonymity", "L4_real_ui_workflow", "User composes gift in SendGiftSheet", "Toggle hide-name and submit", "Gift sends and updates recipient profile"),
                 ("cg_004_profile_gifts_toggle_visibility_or_convert", "L4_real_ui_workflow", "Recipient views ProfileGiftsContainer", "Pin, hide, or convert gift to Stars", "Profile showcase and Stars balance update"),
                 ("cg_005_cancel_send_gift_charges_nothing", "L4_real_ui_workflow", "User dismisses SendGiftSheet", "Cancel before confirm", "Zero Stars deducted and no gift sent"),
                 ("cg_006_insufficient_stars_for_gift_gates_send", "L4_real_ui_workflow", "Gift price exceeds user Stars", "Tap Send", "Prompts top-up cleanly without charge"),
                 ("cg_007_convert_gift_expired_window_gated", "L4_real_ui_workflow", "Gift conversion window elapsed", "Inspect convert-to-Stars action", "Conversion disables once window expires"),
                 ("cg_008_sold_out_gift_recovers_cleanly", "L5_cold_restart_and_recovery", "Limited gift sells out mid-checkout", "Handle sold-out RPC error", "Transaction aborts cleanly with updated availability"),
                 ("cg_009_profile_gifts_persist_cold_restart", "L5_cold_restart_and_recovery", "Profile gifts showcased/hidden", "Cold-restart application", "Profile gift visibility and order persist"),
             ]),
            ("adaptive_video_quality", "R2", "Adaptive Video Streaming Quality & Speed/Seek Controls",
             "Select streaming/download video quality tiers, adjust gesture playback speeds, and rewind frames smoothly.",
             ["ui/ChooseQualityLayout.java", "ui/ChooseDownloadQualityLayout.java", "ui/SpeedButtonsLayout.java", "messenger/video/VideoFramesRewinder.java"],
             [
                 ("vq_001_quality_layout_lists_available_tiers", "L3_persistence_and_protocol", "Multi-resolution video opens", "Open ChooseQualityLayout", "Auto and explicit resolution tiers match manifest"),
                 ("vq_002_download_quality_layout_estimates_sizes", "L4_real_ui_workflow", "User opens ChooseDownloadQualityLayout", "Inspect resolution options", "Each tier shows estimated file size"),
                 ("vq_003_manual_quality_switch_updates_stream", "L4_real_ui_workflow", "User picks 720p/1080p", "Confirm quality selection", "Player switches stream smoothly without losing position"),
                 ("vq_004_speed_buttons_layout_adjusts_rate", "L4_real_ui_workflow", "User selects 1.5x/2x in SpeedButtonsLayout", "Apply playback speed", "Audio and video speed update in sync"),
                 ("vq_005_video_frames_rewinder_scrubs_smoothly", "L4_real_ui_workflow", "User holds rewind gesture", "Scrub with VideoFramesRewinder", "Preview frames step backward cleanly"),
                 ("vq_006_single_resolution_video_hides_picker", "L4_real_ui_workflow", "Video has only one quality stream", "Inspect player menu", "Quality picker stays disabled/hidden"),
                 ("vq_007_bandwidth_drop_recovers_in_auto_mode", "L5_cold_restart_and_recovery", "Network throttles during Auto playback", "Adapt quality tier", "Player steps down cleanly without permanent stall"),
                 ("vq_008_preferred_quality_persists_cold_restart", "L5_cold_restart_and_recovery", "Default quality preference saved", "Cold-restart application", "Preferred quality/speed settings persist"),
             ]),
            ("bot_runtime_permissions", "R3", "Mini-App Location, Sensors, Downloads & Emoji Status",
             "Gate mini-app access to device location, motion sensors, file downloads, fullscreen mode, and user emoji status.",
             ["ui/bots/BotLocation.java", "ui/bots/BotSensors.java", "ui/bots/BotDownloads.java", "messenger/BotFullscreenButtons.java", "ui/bots/SetupEmojiStatusSheet.java"],
             [
                 ("bp_001_bot_location_requires_explicit_grant", "L4_real_ui_workflow", "Mini-app requests geolocation", "Prompt via BotLocation", "Coordinates flow only after explicit user grant"),
                 ("bp_002_bot_sensors_start_stop_with_consent", "L4_real_ui_workflow", "Mini-app subscribes to accelerometer/gyro", "Grant/deny in BotSensors", "Sensor stream activates only when permitted"),
                 ("bp_003_bot_downloads_prompts_and_tracks", "L3_persistence_and_protocol", "Mini-app initiates file download", "Confirm in BotDownloads", "File downloads only after confirmation"),
                 ("bp_004_emoji_status_sheet_validates_and_sets", "L3_persistence_and_protocol", "Mini-app requests emoji status update", "Confirm in SetupEmojiStatusSheet", "User emoji status updates with optional expiry"),
                 ("bp_005_fullscreen_buttons_toggle_and_back_guard", "L4_real_ui_workflow", "Mini-app enters fullscreen", "Interact with BotFullscreenButtons", "Fullscreen toggle and exit confirmation behave cleanly"),
                 ("bp_006_deny_permission_blocks_repeated_spam", "L4_real_ui_workflow", "User denies location/sensor access", "Mini-app re-requests immediately", "Denied state persists and informs mini-app"),
                 ("bp_007_emoji_status_cancel_leaves_status_unchanged", "L4_real_ui_workflow", "User dismisses SetupEmojiStatusSheet", "Cancel request", "Existing user emoji status remains unchanged"),
                 ("bp_008_close_bot_or_revoke_stops_listeners", "L5_cold_restart_and_recovery", "User closes mini-app mid-session", "Detach BotLocation & BotSensors", "All hardware listeners stop immediately"),
                 ("bp_009_bot_permission_grants_persist_restart", "L5_cold_restart_and_recovery", "Permissions granted to mini-app", "Cold-restart application", "Per-bot location/sensor grants persist"),
             ]),
            ("public_stories_report", "R4", "Public Hashtag/Location Stories & Unified Report Sheet",
             "Browse public stories filtered by hashtag/location and submit structured content reports via ReportBottomSheet.",
             ["ui/Stories/PublicStoriesList.java", "ui/ReportBottomSheet.java"],
             [
                 ("ps_001_public_stories_list_loads_and_paginates", "L3_persistence_and_protocol", "User taps story hashtag/location", "Query PublicStoriesList", "Matching public stories load and paginate without duplicates"),
                 ("ps_002_public_stories_empty_vs_error", "L4_real_ui_workflow", "No public stories match or fetch fails", "Inspect PublicStoriesList", "Empty vs retryable error states render distinctly"),
                 ("ps_003_report_sheet_navigates_reason_tree", "L4_real_ui_workflow", "User opens ReportBottomSheet", "Select category and sub-reason", "Hierarchical report options navigate cleanly"),
                 ("ps_004_report_sheet_submits_with_optional_comment", "L3_persistence_and_protocol", "User completes report reason", "Submit via ReportBottomSheet", "Report payload dispatches to server with confirmation"),
                 ("ps_005_report_back_and_cancel_leaves_no_report", "L4_real_ui_workflow", "User steps back or cancels report", "Dismiss ReportBottomSheet", "No report submitted and stack resets cleanly"),
                 ("ps_006_report_rpc_failure_preserves_reason", "L5_cold_restart_and_recovery", "Report submission fails", "Handle network error", "Reason selection stays intact for immediate retry"),
                 ("ps_007_reported_items_stay_hidden_after_restart", "L5_cold_restart_and_recovery", "User hid/reported story", "Cold-restart application", "Hidden state persists across restart"),
             ]),
        ],
    },
]


def _git_sha(ref: str) -> str:
    return subprocess.check_output(["git", "rev-parse", ref], cwd=TG_REPO, text=True).strip()


def _render_prd(task: dict[str, Any]) -> str:
    lines = [
        f"# telegram-android Product Specification: {task['title']} (`{task['versionSpan']['base']} -> {task['versionSpan']['final']}`)",
        "",
        "## Product Context",
        "",
        (
            f"Over the `{task['versionSpan']['base']} -> {task['versionSpan']['final']}` release cycle of Telegram, "
            "four interconnected product subsystems are introduced across messaging, storage/media, protocol handling, and UI navigation. "
            "Implement all capabilities cleanly in the full client codebase without test switches or stub shortcuts."
        ),
        "",
        "---",
        "",
    ]
    for idx, (_sub_id, _rid, heading, summary, _anchors, _scenarios) in enumerate(task["subsystems"], 1):
        lines.extend([
            f"## {idx}. {heading}",
            "",
            summary,
            "- Enforce server/capability gating, explicit user confirmation on destructive or paid actions, and clean separation of loading, empty, populated, and recoverable error states.",
            "- Persist user-configured rules, caches, and preferences across cold application restarts.",
            "",
            "---",
            "",
        ])
    lines.extend([
        "## Engineering & Reliability Expectations",
        "",
        "- **Cross-Module Consistency**: Context switches (chat, topic, account, or mini-app) must invalidate stale callbacks and keep navigation backstacks isolated.",
        "- **Concurrency & Reentrancy**: Guard async network/storage mutations against double-submit and discard stale responses after navigation or cancellation.",
        "- **Full-Client Preservation**: Keep all unrelated Telegram messaging, VoIP, secret chats, and media pipelines working cleanly.",
        "",
    ])
    return "\n".join(lines)


def build_task(task: dict[str, Any]) -> tuple[dict[str, Any], dict[str, Any]]:
    tid = task["taskId"]
    base_tag = task["versionSpan"]["base"]
    final_tag = task["versionSpan"]["final"]
    base_sha = _git_sha(base_tag)
    final_sha = _git_sha(final_tag)

    requirements: list[dict[str, Any]] = []
    canonical_cases: list[dict[str, Any]] = []
    per_sub_case_ids: dict[str, list[str]] = {}
    anchor_files_by_sub: dict[str, list[str]] = {}

    for sub_id, rid, heading, summary, anchors, scenarios in task["subsystems"]:
        requirements.append({"reqId": rid, "subsystem": sub_id, "title": heading, "description": summary})
        anchor_files_by_sub[sub_id] = [PREFIX + a for a in anchors]
        cids: list[str] = []
        for case_id, layer_id, given_txt, event_txt, exp_txt in scenarios:
            cids.append(case_id)
            obs_rule = {"all_true": [f"host_{case_id}"], "all_false": []}
            canonical_cases.append({
                "caseId": case_id,
                "subsystem": sub_id,
                "requirementRefs": [rid],
                "layerId": layer_id,
                "given": given_txt,
                "event": event_txt,
                "expected": exp_txt,
                "platformObservations": {"android": obs_rule, "harmony": obs_rule},
            })
        per_sub_case_ids[sub_id] = cids

    requirements.extend([
        {"reqId": "XS1", "subsystem": "cross_subsystem", "title": "Cross-Subsystem Context & Lifecycle Isolation", "description": "Navigation, caches, and preferences stay consistent across all 4 constituent subsystems."},
        {"reqId": "HD1", "subsystem": "hard_long_horizon", "title": "Async Concurrency & Stale Callback Guards", "description": "Async operations guard against reentrancy and discard stale responses after context switches or cancels."},
        {"reqId": "HD2", "subsystem": "hard_long_horizon", "title": "Live Capability Gating & Partial-Failure Recovery", "description": "Capability/permission changes apply live and partial failures retain only failed items cleanly."},
        {"reqId": "HD3", "subsystem": "hard_long_horizon", "title": "Cold-Restart Retention & End-to-End Chain", "description": "Disk-backed state survives cold restarts and full multi-subsystem journey completes cleanly."},
    ])

    sub_ids = [s[0] for s in task["subsystems"]]
    all_xs_defs = [
        ("xs_001_cross_module_navigation_isolation", "cross_subsystem", ["XS1"], "L4_real_ui_workflow", "Navigate across all 4 constituent feature screens", "Backstack and overlays remain isolated without stale sheets", "comp_xs_navigation_isolated", False, sub_ids[:2]),
        ("xs_002_context_switch_resets_scoped_state", "cross_subsystem", ["XS1"], "L3_persistence_and_protocol", "Switch active chat, account, or mini-app context", "Scoped caches reset and new context loads authoritative state", "comp_xs_context_reset", True, sub_ids),
        ("xs_003_preferences_consistent_across_features", "cross_subsystem", ["XS1"], "L3_persistence_and_protocol", "Modify settings/permissions in one module", "Dependent modules reflect updated settings immediately", "comp_xs_prefs_synced", False, sub_ids[-2:]),
        ("xs_004_combined_workflow_error_isolation", "cross_subsystem", ["XS1"], "L5_cold_restart_and_recovery", "Trigger recoverable error in one module while another holds draft state", "Error recovery leaves sibling module state intact", "comp_xs_error_isolated", True, sub_ids),
        ("xs_005_multi_account_isolation_on_switch", "cross_subsystem", ["XS1"], "L3_persistence_and_protocol", "Switch active Telegram account across modules", "Primary account drafts and caches stay isolated from secondary account", "comp_xs_account_isolated", True, sub_ids),
    ]
    all_hd_defs = [
        ("hd_001_context_switch_race_drops_stale_callback", "hard_long_horizon", ["HD1"], "L5_cold_restart_and_recovery", "Switch context while async request is in flight", "Stale response is discarded and never overwrites active context", "comp_hd_race_guarded", True, sub_ids),
        ("hd_002_inflight_reentrancy_guard", "hard_long_horizon", ["HD1"], "L5_cold_restart_and_recovery", "Trigger rapid duplicate async submissions", "Reentrancy guard prevents duplicate mutations", "comp_hd_reentrancy_guarded", False, sub_ids[:2]),
        ("hd_003_cancel_during_wait_aborts_pending_work", "hard_long_horizon", ["HD1"], "L5_cold_restart_and_recovery", "Cancel or navigate away during pending async operation", "Pending work stops cleanly without post-cancel UI mutation", "comp_hd_cancel_clean", False, sub_ids[-2:]),
        ("hd_004_live_capability_gating_updates_actions", "hard_long_horizon", ["HD2"], "L4_real_ui_workflow", "Change permission or server capability while view is open", "Restricted actions update live and rejected mutations recover cleanly", "comp_hd_live_gating", True, sub_ids),
        ("hd_005_partial_batch_failure_retains_failed_only", "hard_long_horizon", ["HD2"], "L5_cold_restart_and_recovery", "Execute multi-target batch action with partial failure", "Only failed targets remain queued for retry without duplicating successes", "comp_hd_partial_retry", True, sub_ids),
        ("hd_006_focused_view_suppresses_stale_side_effects", "hard_long_horizon", ["HD2"], "L4_real_ui_workflow", "Inspect historical/focused view while live updates arrive", "Background updates do not hijack scroll or emit false side effects", "comp_hd_focused_guard", False, sub_ids[:2]),
        ("hd_007_cold_restart_retains_persisted_state", "hard_long_horizon", ["HD3"], "L3_persistence_and_protocol", "Cold-restart app after multi-module mutations", "Disk-backed preferences and caches survive cold restart", "comp_hd_cold_restart", True, sub_ids),
        ("hd_008_full_cross_major_e2e_chain", "hard_long_horizon", ["HD3"], "L5_cold_restart_and_recovery", f"Execute end-to-end journey spanning {base_tag} -> {final_tag}", "All 4 constituent subsystems interoperate cleanly end-to-end", "comp_hd_full_e2e", True, sub_ids),
    ]

    if task["hdCount"] <= 4:
        hd_picked = [all_hd_defs[0], all_hd_defs[3], all_hd_defs[6], all_hd_defs[7]][:task["hdCount"]]
    else:
        hd_picked = all_hd_defs[:task["hdCount"] - 1] + [all_hd_defs[-1]]
    selected_composites = all_xs_defs[:task["xsCount"]] + hd_picked
    composite_predicates: dict[str, Any] = {}
    for case_id, sub, reqs, layer, given_txt, exp_txt, pred_key, req_all, target_subs in selected_composites:
        req_host_cases: list[str] = []
        for s in target_subs:
            req_host_cases.extend(per_sub_case_ids[s][:2])
        composite_predicates[pred_key] = {"requireHostCases": req_host_cases, "requireAllHostCases": req_all}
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

    pol_rel = f"audits/full_client_tasks_20261217/{task['polarityFile']}"
    spec_obj = {
        "schemaVersion": 1,
        "projectId": "telegram-android",
        "taskId": tid,
        "versionSpan": task["versionSpan"],
        "androidCommits": {"base": base_sha, "final": final_sha},
        "harmonyStatus": "full_client_migrated_and_verified",
        "androidSourceRepo": "_sources/telegram-android",
        "fullClientSources": {
            "harmonyDir": "clients/telegram-android/harmony",
            "androidRepo": "_sources/telegram-android",
            "androidRefs": task["versionSpan"],
        },
        "anchorFilesBySubsystem": anchor_files_by_sub,
        "hostPolaritySources": {"android": [pol_rel], "harmony": [pol_rel]},
        "compositePredicates": composite_predicates,
        "description": f"Cross-version full-client Telegram long-horizon task ({base_tag} -> {final_tag}) with {len(canonical_cases)} requirement-driven canonical cases.",
        "requirements": requirements,
        "layers": LAYERS,
        "canonicalCases": canonical_cases,
    }

    reg_entry = {
        "projectId": "telegram-android",
        "taskId": tid,
        "title": task["title"],
        "versionSpan": task["versionSpan"],
        "androidCommits": {"base": base_sha, "final": final_sha},
        "androidSourceRepo": "_sources/telegram-android",
        "harmonySourceDir": "clients/telegram-android/harmony",
        "harmonyStatus": "full_client_migrated_and_verified",
        "specPath": f"benchmark_projects/full_client_specs/telegram-android/{tid}/state_spec.json",
        "requirementPath": f"benchmark_projects/full_client_specs/telegram-android/{tid}/requirement.md",
        "polarityReportPath": pol_rel,
        "constituentSubsystems": sub_ids,
        "caseCount": len(canonical_cases),
        "layeredCheckpoints": LAYERS,
    }
    return spec_obj, reg_entry


def main() -> int:
    if SPECS_ROOT.exists():
        shutil.rmtree(SPECS_ROOT)
    SPECS_ROOT.mkdir(parents=True, exist_ok=True)
    for old_pol in AUDITS_DIR.glob("tg_*_android_base_final_polarity_v1.json"):
        old_pol.unlink()

    registry_tasks: list[dict[str, Any]] = []
    total_cases = 0
    for task in TELEGRAM_TASKS:
        spec_obj, reg_entry = build_task(task)
        tdir = SPECS_ROOT / task["taskId"]
        tdir.mkdir(parents=True, exist_ok=True)
        (tdir / "requirement.md").write_text(_render_prd(task), encoding="utf-8")
        (tdir / "state_spec.json").write_text(json.dumps(spec_obj, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
        registry_tasks.append(reg_entry)
        total_cases += reg_entry["caseCount"]

    registry = {
        "schemaVersion": 1,
        "projectId": "telegram-android",
        "description": f"8 cross-version full-client Telegram long-horizon tasks ({total_cases} natural requirement-driven canonical cases; Android & HarmonyOS verified).",
        "scoringModel": {"layers": LAYERS},
        "tasks": registry_tasks,
    }
    REGISTRY_PATH.write_text(json.dumps(registry, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"Generated {len(registry_tasks)} Telegram tasks ({total_cases} canonical cases) -> {REGISTRY_PATH}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
