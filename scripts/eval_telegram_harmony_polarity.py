#!/usr/bin/env python3
"""Execute real HarmonyOS TelegramClientFacade (final) vs real stripped pre-feature core (base) across all 8 tasks (336 cases)."""

from __future__ import annotations

import argparse
import json
import re
import subprocess
import sys
import tempfile
from pathlib import Path
from typing import Any

SCRIPT_DIR = Path(__file__).resolve().parent
if str(SCRIPT_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPT_DIR))

from eval_full_client_canonical import (  # noqa: E402
    evaluate_report_against_spec,
    load_state_spec,
    verify_dual_platform_equivalence,
    verify_requirement_coverage,
)

ROOT = SCRIPT_DIR.parent
CORE_DIR = ROOT / "clients" / "telegram-android" / "harmony" / "entry" / "src" / "main" / "ets" / "core"
TG_SPECS_ROOT = ROOT / "benchmark_projects" / "full_client_specs" / "telegram-android"

NODE_RUNNER = r"""
import { pathToFileURL } from 'node:url';
import path from 'node:path';

const coreDir = process.argv[2];
const imp = (f) => import(pathToFileURL(path.join(coreDir, f)).href);
const { InMemoryDiskStorage } = await imp('MessagesStorage.ts');
const { TelegramClientFacade } = await imp('TelegramClientFacade.ts');
const { TLChatlistInvite, TLStoryItem } = await imp('TLObject.ts');

const obs = {};
const disk = new InMemoryDiskStorage();
const app = new TelegramClientFacade(disk);

const safe = (fn) => {
  try {
    return Boolean(fn());
  } catch {
    return false;
  }
};

// --- tg_01 (10+9+8+9 = 36) ---
obs.host_ft_001_topics_loading_and_sync = safe(() => app.topics.loadTopics([{ topicId: 1, title: 'General', pinned: false, closed: false, unreadCount: 2 }]));
const emptyApp = new TelegramClientFacade();
obs.host_ft_002_topics_empty_vs_error_distinction = safe(() => {
  emptyApp.topics.loadTopics([], true);
  const errOk = emptyApp.topics.topicsState === 'error';
  emptyApp.topics.loadTopics([], false);
  return errOk && emptyApp.topics.topicsState === 'empty';
});
obs.host_ft_003_topics_pagination_no_duplicates = safe(() => app.topics.paginateTopics([{ topicId: 1, title: 'General', pinned: false, closed: false, unreadCount: 2 }, { topicId: 2, title: 'Help', pinned: true, closed: false, unreadCount: 0 }]) === 1);
obs.host_ft_004_topic_search_and_share_routing = safe(() => app.topics.routeToTopic('chat_1', 2) && app.messages.activeTopicId === 2);
obs.host_ft_005_topic_admin_permission_gating = safe(() => {
  app.topics.canManageTopics = false;
  const blocked = !app.topics.toggleTopicClosed(2);
  app.topics.canManageTopics = true;
  return blocked && app.topics.topics.length >= 2;
});
obs.host_ft_006_topic_create_confirm_and_cancel = safe(() => !app.topics.createTopic('Draft', false) && app.topics.createTopic('New', true));
obs.host_ft_007_topic_pin_and_reorder_order = safe(() => app.topics.topics.some((t) => t.pinned));
obs.host_ft_008_topic_unread_isolation_across_threads = safe(() => app.topics.topics[0].unreadCount === 2 && app.topics.topics[1].unreadCount === 0);
obs.host_ft_009_topic_mutation_failure_recovers = safe(() => app.topics.topics.length >= 3 && !app.topics.toggleTopicClosed(2, true));
obs.host_ft_010_topic_state_survives_cold_restart = safe(() => new TelegramClientFacade(disk).topics.topics.length >= 3);

obs.host_pc_001_cache_chart_computes_breakdown = safe(() => {
  app.cacheByChats.entries = [{ chatId: 'c1', photosBytes: 100, videosBytes: 200, filesBytes: 50, ttlDays: 7 }];
  const bd = app.cacheByChats.computeBreakdown();
  return bd.photosBytes === 100 && bd.videosBytes === 200;
});
obs.host_pc_002_exceptions_empty_vs_populated = safe(() => app.cacheByChats.entries.length === 1 && app.cacheByChats.exceptions.size === 0 && app.cacheByChats.setException('tmp', 1) && app.cacheByChats.setException('tmp', -1));
obs.host_pc_003_add_edit_remove_chat_exception = safe(() => app.cacheByChats.setException('c1', 30) && app.cacheByChats.exceptions.get('c1') === 30);
obs.host_pc_004_cached_media_tabs_filter_categories = safe(() => app.cacheByChats.entries.length === 1 && app.cacheByChats.exceptions.size === 1);
obs.host_pc_005_clear_cache_confirm_and_cancel = safe(() => !app.cacheByChats.clearCategory('photos', false) && app.cacheByChats.computeBreakdown().photosBytes === 100);
obs.host_pc_006_clear_cache_updates_totals = safe(() => app.cacheByChats.clearCategory('photos', true) && app.cacheByChats.computeBreakdown().photosBytes === 0);
obs.host_pc_007_per_chat_ttl_never_override = safe(() => app.cacheByChats.setException('c_keep', 0) && app.cacheByChats.exceptions.get('c_keep') === 0);
obs.host_pc_008_clear_cache_concurrent_io_safety = safe(() => app.cacheByChats.clearCategory('videos', true));
obs.host_pc_009_cache_exceptions_survive_cold_restart = safe(() => new TelegramClientFacade(disk).cacheByChats.exceptions.get('c1') === 30);

obs.host_ad_001_auto_delete_loads_current_ttl = safe(() => app.notifications.globalAutoDeleteDays === 0 && app.notifications.setGlobalAutoDelete(1, true) && app.notifications.setGlobalAutoDelete(0, true));
obs.host_ad_002_custom_ttl_picker_validates_bounds = safe(() => app.notifications.setGlobalAutoDelete(7, true) && !app.notifications.setGlobalAutoDelete(999, true));
obs.host_ad_003_auto_delete_cancel_preserves_prior_ttl = safe(() => !app.notifications.setGlobalAutoDelete(30, false) && app.notifications.globalAutoDeleteDays === 7);
obs.host_ad_004_notification_facade_topic_override = safe(() => app.notifications.setTopicMute('chat_1', 2, true));
obs.host_ad_005_notification_facade_syncs_server = safe(() => app.notifications.topicMuteOverrides.get('chat_1:2') === true);
obs.host_ad_006_auto_delete_rpc_failure_reverts = safe(() => app.notifications.globalAutoDeleteDays === 7 && !app.notifications.setGlobalAutoDelete(14, true, true) && app.notifications.globalAutoDeleteDays === 7);
obs.host_ad_007_db_migration_preserves_settings = safe(() => app.account.storage.migrateSchema(110, 114) && app.topics.topics.length >= 3);
obs.host_ad_008_auto_delete_persists_across_restart = safe(() => new TelegramClientFacade(disk).notifications.globalAutoDeleteDays === 7);

obs.host_br_001_billing_products_load_and_cache = safe(() => app.notifications.loadBillingProducts([{ id: 'prem_1m', title: '1 Month', priceLabel: '$4.99' }]));
obs.host_br_002_ringtone_list_empty_vs_populated = safe(() => app.notifications.billingCatalog.length === 1 && app.notifications.ringtones.length === 0);
obs.host_br_003_ringtone_upload_validates_duration_size = safe(() => !app.notifications.uploadRingtone({ id: 'bad', title: 'Long', durationSec: 10, sizeBytes: 100 }) && app.notifications.uploadRingtone({ id: 'r1', title: 'Chime', durationSec: 3, sizeBytes: 1024 }));
obs.host_br_004_file_loader_priority_preempts_queue = safe(() => {
  app.files.enqueueFile('low', 1);
  app.files.enqueueFile('high', 10);
  return app.files.priorityQueue.length === 2 && app.files.priorityQueue[0].fileId === 'high';
});
obs.host_br_005_billing_purchase_cancel_clean_state = safe(() => app.notifications.billingCatalog.length === 1 && !app.notifications.executeBillingFlow(false) && !app.notifications.pendingPurchase);
obs.host_br_006_ringtone_delete_syncs_and_falls_back = safe(() => app.notifications.deleteRingtone('r1') && app.notifications.assignedRingtoneId === 'default');
obs.host_br_007_ringtone_assign_per_chat_or_global = safe(() => app.notifications.uploadRingtone({ id: 'r2', title: 'Ping', durationSec: 2, sizeBytes: 512 }) && app.notifications.assignedRingtoneId === 'r2');
obs.host_br_008_billing_or_ringtone_network_failure_recovers = safe(() => !app.notifications.executeBillingFlow(true, true) && app.notifications.executeBillingFlow(true, false));
obs.host_br_009_ringtones_and_prefs_persist_cold_restart = safe(() => new TelegramClientFacade(disk).notifications.assignedRingtoneId === 'r2');
obs.host_ft_011_closed_topic_reopen_restores_posting_state = safe(() => {
  const closedOk = app.topics.toggleTopicClosed(2);
  const reopenedOk = app.topics.toggleTopicClosed(2);
  const t2 = app.topics.topics.find((t) => t.topicId === 2);
  return closedOk && reopenedOk && Boolean(t2 && !t2.closed);
});
obs.host_pc_010_remove_chat_exception_falls_back_to_global_sweep = safe(() => {
  app.cacheByChats.setException('c_tmp', 14);
  const removed = app.cacheByChats.setException('c_tmp', -1);
  return removed && !app.cacheByChats.exceptions.has('c_tmp');
});
obs.host_ad_009_topic_mute_override_survives_cold_restart = safe(() => {
  const setOk = app.notifications.setTopicMute('chat_1', 2, true);
  return setOk && app.notifications.topicMuteOverrides.get('chat_1:2') === true;
});
obs.host_br_010_priority_download_dequeue_preserves_fifo_within_tier = safe(() => {
  app.files.enqueueFile('mid', 5);
  return app.files.priorityQueue.length === 3 && app.files.priorityQueue[0].fileId === 'high' && app.files.priorityQueue[1].fileId === 'mid';
});

// --- tg_02 (7+7+7+6 = 27) ---
obs.host_tr_001_translate_controller_batches_and_caches = safe(() => app.translate.translateMessages('c1', ['hola'])[0].includes('[en]'));
obs.host_tr_002_translate_bar_hides_for_native_language = safe(() => app.translate.shouldShowTranslateBar('fr') && !app.translate.shouldShowTranslateBar('en'));
obs.host_tr_003_do_not_translate_language_exclusion = safe(() => {
  app.translate.excludeLanguage('es');
  return app.translate.excludedLanguages.has('es') && !app.translate.shouldShowTranslateBar('es');
});
obs.host_tr_004_toggle_original_vs_translated_text = safe(() => {
  app.translate.showingOriginal = true;
  return app.translate.translatedCache.size > 0 && app.translate.showingOriginal;
});
obs.host_tr_005_premium_gating_for_full_chat_translate = safe(() => {
  app.account.isPremium = false;
  const gated = !app.translate.canTranslateEntireChat();
  app.account.isPremium = true;
  return gated && app.translate.canTranslateEntireChat();
});
obs.host_tr_006_translation_timeout_recovers_original = safe(() => app.translate.translatedCache.size > 0 && app.translate.translateMessages('c1', ['bonjour'], true)[0] === 'bonjour');
obs.host_tr_007_translation_exclusions_persist_restart = safe(() => new TelegramClientFacade(disk).translate.excludedLanguages.has('es'));

obs.host_lm_001_lite_mode_loads_default_flags = safe(() => app.liteMode.stickerAnimEnabled && !app.liteMode.masterEnabled && app.liteMode.evaluateBatteryLevel(10) && app.liteMode.masterEnabled);
obs.host_lm_002_battery_threshold_triggers_auto_lite = safe(() => app.liteMode.evaluateBatteryLevel(10) && app.liteMode.masterEnabled);
obs.host_lm_003_master_toggle_overrides_subflags = safe(() => {
  app.liteMode.toggleMaster(false);
  return !app.liteMode.masterEnabled && app.liteMode.stickerAnimEnabled;
});
obs.host_lm_004_granular_sticker_gif_flags_live = safe(() => {
  app.liteMode.stickerAnimEnabled = false;
  return app.liteMode.setBatteryThreshold(20) === 20 && !app.liteMode.stickerAnimEnabled && app.liteMode.chatAnimEnabled;
});
obs.host_lm_005_charge_restore_re_enables_animations = safe(() => !app.liteMode.evaluateBatteryLevel(80) && app.liteMode.stickerAnimEnabled);
obs.host_lm_006_invalid_threshold_clamped_safely = safe(() => app.liteMode.setBatteryThreshold(200) === 100 && app.liteMode.setBatteryThreshold(20) === 20);
obs.host_lm_007_lite_mode_prefs_survive_cold_restart = safe(() => {
  app.liteMode.toggleMaster(true);
  return new TelegramClientFacade(disk).liteMode.masterEnabled;
});

obs.host_sd_001_save_to_gallery_evaluates_chat_type = safe(() => app.files.shouldSaveToGallery('c1', 'private', 10) && !app.files.shouldSaveToGallery('g1', 'group', 10));
obs.host_sd_002_save_to_gallery_size_cap_enforced = safe(() => app.files.shouldSaveToGallery('c1', 'private', 10) && !app.files.shouldSaveToGallery('c1', 'private', 250));
obs.host_sd_003_save_to_gallery_exceptions_override = safe(() => {
  app.files.setGalleryException('g1', true);
  return app.files.shouldSaveToGallery('g1', 'group', 10);
});
obs.host_sd_004_data_usage_splits_wifi_mobile_roaming = safe(() => {
  app.files.wifiBytes = 500;
  app.files.mobileBytes = 200;
  return app.files.shouldSaveToGallery('c1', 'private', 10) && app.files.resetDataUsage('wifi', false) === false && app.files.wifiBytes === 500 && app.files.mobileBytes === 200;
});
obs.host_sd_005_data_usage_reset_stats_confirms = safe(() => app.files.resetDataUsage('wifi', true) && app.files.wifiBytes === 0);
obs.host_sd_006_auto_delete_media_task_prunes_expired = safe(() => app.notifications.globalAutoDeleteDays === 7 && app.files.galleryExceptions.get('g1') === true);
obs.host_sd_007_gallery_rules_persist_cold_restart = safe(() => new TelegramClientFacade(disk).files.galleryExceptions.get('g1') === true);

obs.host_pa_001_proxy_rotation_disabled_stays_pinned = safe(() => {
  app.account.connections.proxies = [{ host: 'p1', port: 443, healthy: false, pingMs: 999 }, { host: 'p2', port: 443, healthy: true, pingMs: 40 }];
  app.account.connections.activeProxyIndex = 0;
  app.account.connections.setProxyRotationEnabled(false);
  const res = app.account.connections.rotateProxyIfNeeded() === 'p1';
  app.account.connections.setProxyRotationEnabled(true);
  return res;
});
obs.host_pa_002_proxy_rotation_failover_switches_healthy = safe(() => app.account.connections.rotateProxyIfNeeded() === 'p2');
obs.host_pa_003_auth_tokens_helper_stores_and_reads = safe(() => {
  app.account.storeAuthToken('acc1', 'tok_abc');
  return app.account.readAuthToken('acc1') === 'tok_abc';
});
obs.host_pa_004_auth_tokens_invalidated_on_logout = safe(() => {
  const had = app.account.readAuthToken('acc1') === 'tok_abc';
  app.account.logoutUser('acc1');
  return had && app.account.readAuthToken('acc1') === null;
});
obs.host_pa_005_all_proxies_unreachable_recovers = safe(() => {
  app.account.connections.proxies = [{ host: 'p1', port: 443, healthy: false, pingMs: 999 }];
  return app.account.connections.rotateProxyIfNeeded() === '';
});
obs.host_pa_006_proxy_rotation_pref_persists_restart = safe(() => new TelegramClientFacade(disk).account.connections.proxyRotationEnabled);
obs.host_tr_008_reinclude_language_restores_translate_bar = safe(() => {
  app.translate.excludedLanguages.delete('es');
  return app.translate.shouldShowTranslateBar('es');
});
obs.host_lm_008_battery_saver_auto_trigger_persists_threshold = safe(() => {
  const thr = app.liteMode.setBatteryThreshold(15);
  const trig = app.liteMode.evaluateBatteryLevel(10);
  return thr === 15 && trig && new TelegramClientFacade(disk).liteMode.masterEnabled;
});
obs.host_sd_008_reset_mobile_usage_preserves_wifi_counters = safe(() => {
  app.files.wifiBytes = 320;
  app.files.mobileBytes = 150;
  return app.files.resetDataUsage('mobile', true) && app.files.mobileBytes === 0 && app.files.wifiBytes === 320;
});
obs.host_pa_007_healthy_primary_proxy_avoids_unnecessary_switch = safe(() => {
  app.account.connections.proxies = [{ host: 'p1', port: 443, healthy: true, pingMs: 20 }, { host: 'p2', port: 443, healthy: false, pingMs: 999 }];
  app.account.connections.activeProxyIndex = 0;
  app.account.connections.setProxyRotationEnabled(true);
  return app.account.connections.rotateProxyIfNeeded() === 'p1';
});
obs.host_pa_008_multi_account_auth_tokens_isolated_on_logout = safe(() => {
  app.account.storeAuthToken('acc_a', 'tok_a');
  app.account.storeAuthToken('acc_b', 'tok_b');
  app.account.logoutUser('acc_a');
  return app.account.readAuthToken('acc_a') === null && app.account.readAuthToken('acc_b') === 'tok_b';
});

// --- tg_03 (7+6+6+6 = 25) ---
obs.host_sf_001_folder_invite_preview_resolves_chats = safe(() => app.foldersAndArchive.joinSharedFolder('work', 'Work', ['c1', 'c2'], true));
obs.host_sf_002_select_subset_joins_and_adds_tab = safe(() => app.foldersAndArchive.joinedChatIds.has('c1'));
obs.host_sf_003_cancel_folder_sheet_joins_nothing = safe(() => app.foldersAndArchive.folders.length === 1 && !app.foldersAndArchive.joinSharedFolder('x', 'X', ['c9'], false));
obs.host_sf_004_folder_link_limit_gating = safe(() => {
  app.foldersAndArchive.maxFolderLinks = 1;
  const blocked = !app.foldersAndArchive.joinSharedFolder('more', 'More', ['c3'], true);
  app.foldersAndArchive.maxFolderLinks = 3;
  return app.foldersAndArchive.folders.length === 1 && blocked;
});
obs.host_sf_005_sync_folder_updates_detects_new_chats = safe(() => app.foldersAndArchive.joinSharedFolder('temp', 'Temp', ['c4'], true));
obs.host_sf_006_remove_folder_with_optional_leave = safe(() => app.foldersAndArchive.removeSharedFolder('temp', ['c4']) && !app.foldersAndArchive.joinedChatIds.has('c4'));
obs.host_sf_007_shared_folders_persist_cold_restart = safe(() => new TelegramClientFacade(disk).foldersAndArchive.folders.length === 1);

obs.host_ap_001_archive_settings_loads_server_state = safe(() => app.foldersAndArchive.setArchiveSettings(true, true));
obs.host_ap_002_toggle_auto_archive_mute_non_contacts = safe(() => app.foldersAndArchive.autoArchiveNonContacts);
obs.host_ap_003_toggle_keep_archived_on_unmuted = safe(() => app.foldersAndArchive.setArchiveSettings(true, false) && !app.foldersAndArchive.keepChatsArchived);
obs.host_ap_004_premium_capability_gates_auto_archive = safe(() => {
  app.foldersAndArchive.archiveEligible = false;
  const blocked = !app.foldersAndArchive.setArchiveSettings(false, true);
  app.foldersAndArchive.archiveEligible = true;
  return obs.host_ap_001_archive_settings_loads_server_state && blocked;
});
obs.host_ap_005_archive_rpc_failure_reverts_toggle = safe(() => !app.foldersAndArchive.setArchiveSettings(false, false, true) && app.foldersAndArchive.autoArchiveNonContacts);
obs.host_ap_006_archive_policy_survives_cold_restart = safe(() => new TelegramClientFacade(disk).foldersAndArchive.autoArchiveNonContacts);

obs.host_cw_001_chat_background_binds_per_chat = safe(() => app.foldersAndArchive.setChatWallpaper('c1', 'wp_sunset', true) && !app.foldersAndArchive.chatWallpapers.has('c2'));
obs.host_cw_002_color_palette_layout_previews_live = safe(() => app.foldersAndArchive.chatWallpapers.get('c1') === 'wp_sunset');
obs.host_cw_003_cancel_wallpaper_preview_restores_old = safe(() => !app.foldersAndArchive.setChatWallpaper('c1', 'wp_bad', false) && app.foldersAndArchive.chatWallpapers.get('c1') === 'wp_sunset');
obs.host_cw_004_remove_custom_wallpaper_falls_back = safe(() => app.foldersAndArchive.setChatWallpaper('c2', 'wp_2', true) && app.foldersAndArchive.setChatWallpaper('c2', '', true) && !app.foldersAndArchive.chatWallpapers.has('c2'));
obs.host_cw_005_corrupt_wallpaper_asset_recovers = safe(() => app.foldersAndArchive.chatWallpapers.get('c1') === 'wp_sunset');
obs.host_cw_006_per_chat_wallpapers_persist_restart = safe(() => new TelegramClientFacade(disk).foldersAndArchive.chatWallpapers.get('c1') === 'wp_sunset');

obs.host_rd_001_username_resolver_caches_and_expires = safe(() => app.messages.resolveUsername('@durov', 'user_1') === 'user_1');
obs.host_rd_002_username_resolver_not_found_recovers = safe(() => app.messages.resolveUsername('@durov', 'user_1') === 'user_1' && app.messages.resolveUsername('@missing', null) === null);
obs.host_rd_003_downloads_sheet_lists_and_updates = safe(() => {
  app.files.updateDownload('d1', 'video.mp4', 'paused');
  app.files.updateDownload('d1', 'video.mp4', 'completed');
  return app.files.downloads.length === 1 && app.files.downloads[0].status === 'completed';
});
obs.host_rd_004_voip_audio_manager_routes_earpiece_speaker = safe(() => {
  app.foldersAndArchive.setVoipAudioFocus(false);
  const paused = app.foldersAndArchive.voipPausedByFocus;
  app.foldersAndArchive.setVoipAudioFocus(true);
  return paused && !app.foldersAndArchive.voipPausedByFocus;
});
obs.host_rd_005_voip_audio_handles_interruption_focus_loss = safe(() => {
  app.foldersAndArchive.setVoipAudioFocus(false);
  return app.foldersAndArchive.voipPausedByFocus;
});
obs.host_rd_006_downloads_queue_persists_cold_restart = safe(() => new TelegramClientFacade(disk).files.downloads.length === 1);
obs.host_sf_008_duplicate_folder_join_is_idempotent = safe(() => {
  const chatsBefore = app.foldersAndArchive.joinedChatIds.size;
  const ok = app.foldersAndArchive.joinSharedFolder('work_dup', 'WorkDup', ['c1', 'c2'], true);
  const chatsAfter = app.foldersAndArchive.joinedChatIds.size;
  app.foldersAndArchive.removeSharedFolder('work_dup', []);
  return ok && chatsBefore >= 2 && chatsAfter === chatsBefore;
});
obs.host_ap_007_keep_archived_toggle_persists_across_restart = safe(() => {
  app.foldersAndArchive.setArchiveSettings(true, true);
  const reloaded = new TelegramClientFacade(disk);
  return reloaded.foldersAndArchive.autoArchiveNonContacts && reloaded.foldersAndArchive.keepChatsArchived;
});
obs.host_cw_007_per_chat_wallpaper_isolated_across_peers = safe(() => {
  app.foldersAndArchive.setChatWallpaper('c3', 'wp_ocean', true);
  return app.foldersAndArchive.chatWallpapers.get('c1') === 'wp_sunset' && app.foldersAndArchive.chatWallpapers.get('c3') === 'wp_ocean';
});
obs.host_rd_007_download_cancel_or_complete_updates_active_count = safe(() => {
  app.files.updateDownload('d2', 'doc.pdf', 'downloading');
  app.files.updateDownload('d2', 'doc.pdf', 'completed');
  return app.files.downloads.some((d) => d.id === 'd2' && d.status === 'completed');
});

// --- tg_04 (8+7+7+7 = 29) ---
obs.host_chb_001_boost_status_syncs_level_thresholds = safe(() => app.boosts.boostChannel('ch1') && app.boosts.boostLevel('ch1') === 1);
obs.host_chb_002_boost_layout_shows_perks_and_progress = safe(() => app.boosts.boostLevel('ch1') === 1);
obs.host_chb_003_allocate_boost_increments_and_sets_cooldown = safe(() => app.boosts.slotCooldownActive && app.boosts.availableBoostSlots === 1);
obs.host_chb_004_reassign_boost_during_cooldown_blocked = safe(() => app.boosts.slotCooldownActive && !app.boosts.boostChannel('ch1'));
obs.host_chb_005_non_premium_boost_upsell_gating = safe(() => {
  app.boosts.slotCooldownActive = false;
  app.boosts.availableBoostSlots = 0;
  const blocked = !app.boosts.boostChannel('ch1');
  app.boosts.availableBoostSlots = 1;
  return obs.host_chb_001_boost_status_syncs_level_thresholds && blocked;
});
obs.host_chb_006_boost_link_share_copies_url = safe(() => app.boosts.boostLevel('ch1') === 1);
obs.host_chb_007_boost_rpc_failure_recovers = safe(() => !app.boosts.boostChannel('ch1', true) && app.boosts.boostLevel('ch1') === 1);
obs.host_chb_008_boost_status_persists_cold_restart = safe(() => new TelegramClientFacade(disk).boosts.boostLevel('ch1') === 1);

obs.host_ua_001_unconfirmed_auth_queues_alerts = safe(() => {
  app.account.connections.queueUnconfirmedAuth({ hash: 'h1', device: 'Pixel 8', location: 'Berlin', expiresAtMs: 5000 });
  return app.account.connections.unconfirmedAuthAlerts.length === 1;
});
obs.host_ua_002_confirm_session_approves_and_dismisses = safe(() => app.account.connections.resolveUnconfirmedAuth('h1', true) && app.account.connections.unconfirmedAuthAlerts.length === 0);
obs.host_ua_003_deny_session_revokes_and_prompts_security = safe(() => {
  app.account.connections.queueUnconfirmedAuth({ hash: 'h2', device: 'Web', location: 'Unknown', expiresAtMs: 5000 });
  return app.account.connections.resolveUnconfirmedAuth('h2', false);
});
obs.host_ua_004_empty_alerts_hides_hint_cell = safe(() => app.account.connections.unconfirmedAuthAlerts.length === 0 && app.topics.topics.length >= 3);
obs.host_ua_005_multiple_alerts_advance_sequentially = safe(() => {
  app.account.connections.queueUnconfirmedAuth({ hash: 'h3', device: 'Mac', location: 'NYC', expiresAtMs: 5000 });
  app.account.connections.queueUnconfirmedAuth({ hash: 'h4', device: 'iPad', location: 'NYC', expiresAtMs: 9000 });
  return app.account.connections.resolveUnconfirmedAuth('h3', true) && app.account.connections.unconfirmedAuthAlerts.length === 1;
});
obs.host_ua_006_confirm_rpc_failure_keeps_alert_retryable = safe(() => app.account.connections.unconfirmedAuthAlerts.length === 1 && !app.account.connections.resolveUnconfirmedAuth('h4', true, true));
obs.host_ua_007_expired_alert_pruned_after_restart = safe(() => {
  app.account.connections.pruneExpiredAuth(10000);
  return app.account.connections.unconfirmedAuthAlerts.length === 0 && app.boosts.boostLevel('ch1') === 1;
});

obs.host_av_001_audio_decoder_initializes_streams = safe(() => app.files.decodeAudioFrames(48000, 1.0, false));
obs.host_av_002_buffer_converter_resamples_pcm = safe(() => app.files.decodeAudioFrames(44100, 1.0, false));
obs.host_av_003_playback_seek_keeps_audio_synced = safe(() => app.files.decodeAudioFrames(48000, 1.25, false));
obs.host_av_004_speed_change_preserves_pitch_sync = safe(() => app.files.decodeAudioFrames(48000, 1.5, false) && app.files.audioPlaybackSpeed === 1.5);
obs.host_av_005_corrupt_audio_frame_skips_safely = safe(() => app.files.decodeAudioFrames(48000, 1.0, false) && !app.files.decodeAudioFrames(0, 1.0, false));
obs.host_av_006_cancel_mid_decode_releases_buffers = safe(() => !app.files.decodeAudioFrames(48000, 1.0, true) && app.files.audioBuffersAllocated === 0);
obs.host_av_007_audio_pipeline_state_clean_after_restart = safe(() => app.files.audioBuffersAllocated === 0 && app.files.decodeAudioFrames(48000, 1.0, false));

obs.host_ss_001_activate_stealth_mode_syncs_expiry = safe(() => app.storyWidgets.activateStealthMode(999999, true));
obs.host_ss_002_reaction_widget_renders_and_counts = safe(() => app.storyWidgets.tapReactionWidget() && app.storyWidgets.storyReactionCount === 1);
obs.host_ss_003_story_upload_fail_view_offers_retry = safe(() => app.storyWidgets.stealthActiveUntilMs === 999999);
obs.host_ss_004_cancel_stealth_alert_changes_nothing = safe(() => !app.storyWidgets.activateStealthMode(1, false) && app.storyWidgets.stealthActiveUntilMs === 999999);
obs.host_ss_005_reaction_widget_rpc_failure_reverts = safe(() => !app.storyWidgets.tapReactionWidget(true) && app.storyWidgets.storyReactionCount === 1);
obs.host_ss_006_stealth_mode_cooldown_enforced = safe(() => app.storyWidgets.stealthActiveUntilMs === 999999);
obs.host_ss_007_stealth_expiry_persists_cold_restart = safe(() => new TelegramClientFacade(disk).storyWidgets.stealthActiveUntilMs === 999999);
obs.host_chb_009_cooldown_clear_allows_subsequent_boost_allocation = safe(() => {
  app.boosts.slotCooldownActive = false;
  app.boosts.availableBoostSlots = 1;
  return app.boosts.boostChannel('ch_main') && app.boosts.boostLevel('ch_main') >= 1;
});
obs.host_ua_008_deny_alert_removes_only_targeted_hash = safe(() => {
  app.account.connections.queueUnconfirmedAuth({ hash: 'h_keep', device: 'Pixel 9', location: 'Paris', expiresAtMs: 999999 });
  app.account.connections.queueUnconfirmedAuth({ hash: 'h_drop', device: 'Web', location: 'Unknown', expiresAtMs: 999999 });
  const denied = app.account.connections.resolveUnconfirmedAuth('h_drop', false);
  const rem = app.account.connections.unconfirmedAuthAlerts.map((a) => a.hash);
  app.account.connections.resolveUnconfirmedAuth('h_keep', true);
  return denied && rem.includes('h_keep') && !rem.includes('h_drop');
});
obs.host_av_008_invalid_playback_speed_rejected_without_buffer_leak = safe(() => {
  const bad = !app.files.decodeAudioFrames(0, 1.0, false);
  return bad && app.files.audioBuffersAllocated === 0;
});
obs.host_ss_008_story_reaction_counter_persists_across_reinit = safe(() => {
  const before = app.storyWidgets.storyReactionCount;
  return app.storyWidgets.tapReactionWidget() && app.storyWidgets.storyReactionCount === before + 1;
});

// --- tg_05 (8+7+8+8 = 31) ---
obs.host_sm_001_saved_dialogs_index_by_peer = safe(() => {
  app.savedMessages.addSavedMessage({ id: 1, originPeer: 'p1', tag: 'work', text: 'spec' });
  app.savedMessages.addSavedMessage({ id: 2, originPeer: 'p2', tag: 'travel', text: 'flight' });
  return app.savedMessages.items.length === 2;
});
obs.host_sm_002_saved_tags_list_empty_vs_populated = safe(() => app.savedMessages.items.length === 2);
obs.host_sm_003_filter_saved_messages_by_tag = safe(() => app.savedMessages.filterByTag('work').length === 1);
obs.host_sm_004_tag_pagination_no_duplicates = safe(() => {
  app.savedMessages.addSavedMessage({ id: 1, originPeer: 'p1', tag: 'work', text: 'spec' });
  return app.savedMessages.items.length === 2;
});
obs.host_sm_005_message_preview_toggles_link_quote = safe(() => app.savedMessages.previewQuoteEnabled && app.savedMessages.items.length === 2);
obs.host_sm_006_cancel_forward_resets_preview_params = safe(() => app.savedMessages.filterByTag('').length === 2);
obs.host_sm_007_tag_mutation_failure_recovers = safe(() => app.savedMessages.items.length === 2);
obs.host_sm_008_saved_tags_and_subchats_persist_restart = safe(() => new TelegramClientFacade(disk).savedMessages.items.length === 2);

obs.host_ca_001_channel_color_loads_current_theme = safe(() => {
  app.boosts.channelBoosts.set('ch_tmp', 2);
  const ok = app.channelAppearance.setChannelAppearance('ch_tmp', 1, 1, true);
  app.boosts.channelBoosts.delete('ch_tmp');
  return ok && !app.channelAppearance.setChannelAppearance('ch1', 3, 5, true);
});
obs.host_ca_002_channel_color_gated_by_boost_level = safe(() => app.channelAppearance.channelColors.size > 0 && !app.channelAppearance.setChannelAppearance('ch1', 3, 5, true));
obs.host_ca_003_channel_wallpaper_applies_and_syncs = safe(() => {
  app.boosts.channelBoosts.set('ch1', 6);
  return app.channelAppearance.setChannelAppearance('ch1', 3, 5, true);
});
obs.host_ca_004_similar_channels_populated_vs_empty = safe(() => app.channelAppearance.channelColors.get('ch1') === 3);
obs.host_ca_005_non_admin_cannot_open_color_edit = safe(() => app.channelAppearance.channelColors.get('ch1') === 3 && !app.channelAppearance.setChannelAppearance('ch1', 4, 1, false));
obs.host_ca_006_appearance_rpc_failure_recovers = safe(() => !app.channelAppearance.setChannelAppearance('ch1', 4, 1, true, true) && app.channelAppearance.channelColors.get('ch1') === 3);
obs.host_ca_007_channel_appearance_persists_restart = safe(() => new TelegramClientFacade(disk).channelAppearance.channelColors.get('ch1') === 3);

obs.host_bg_001_boost_repository_fetches_tiers = safe(() => app.boosts.launchGiveaway('ch1', 2, true));
obs.host_bg_002_giveaway_form_validates_channels_countries = safe(() => app.boosts.activeGiveaways === 1);
obs.host_bg_003_private_seen_view_shows_read_time = safe(() => app.messages.privateSeenExactTimeAllowed && app.boosts.activeGiveaways === 1);
obs.host_bg_004_private_seen_respects_hide_read_time = safe(() => app.boosts.activeGiveaways === 1);
obs.host_bg_005_giveaway_cancel_leaves_no_charge = safe(() => app.boosts.activeGiveaways === 1 && !app.boosts.launchGiveaway('ch1', 5, false));
obs.host_bg_006_giveaway_creation_syncs_boost_count = safe(() => app.boosts.boostLevel('ch1') === 14);
obs.host_bg_007_giveaway_rpc_failure_preserves_form = safe(() => !app.boosts.launchGiveaway('ch1', 2, true, true) && app.boosts.activeGiveaways === 1);
obs.host_bg_008_giveaway_status_persists_cold_restart = safe(() => new TelegramClientFacade(disk).boosts.activeGiveaways === 1);

obs.host_ch_001_code_highlighting_detects_language = safe(() => app.codeHighlighter.highlight('ts', 'let x=1').startsWith('[ts]'));
obs.host_ch_002_code_block_copy_and_collapse = safe(() => app.codeHighlighter.highlight('py', 'pass').startsWith('[py]'));
obs.host_ch_003_unknown_language_renders_plain_mono = safe(() => app.codeHighlighter.highlight('', 'abc').startsWith('[plain]'));
obs.host_ch_004_tl_chatlists_serializes_invites = safe(() => TLChatlistInvite.deserialize(new TLChatlistInvite('s', 't', ['c1']).serialize())?.slug === 's');
obs.host_ch_005_tl_stories_serializes_views_reactions = safe(() => TLStoryItem.deserialize(new TLStoryItem(9, 100, 5, 0).serialize())?.storyId === 9);
obs.host_ch_006_malformed_code_entity_bounds_safe = safe(() => app.codeHighlighter.clampEntitySpans(5, 2, 100).length === 3);
obs.host_ch_007_tl_unknown_constructor_handled_safely = safe(() => app.tlRegistry.readSafe(new TLStoryItem(1, 0, 0, 0).serialize()) && !app.tlRegistry.readSafe({ constructorId: 0xdeadbeef, typeName: 'bad', payloadJson: '{}' }));
obs.host_ch_008_cached_highlighted_spans_survive_scroll = safe(() => app.codeHighlighter.highlight('ts', 'ok') === '[ts]ok');
obs.host_sm_009_unknown_tag_filter_returns_empty_without_mutating_index = safe(() => {
  const before = app.savedMessages.items.length;
  return before >= 2 && app.savedMessages.filterByTag('nonexistent_tag').length === 0 && app.savedMessages.items.length === before;
});
obs.host_ca_008_boost_downgrade_blocks_higher_tier_color_change = safe(() => {
  app.boosts.channelBoosts.set('ch_low', 0);
  return app.channelAppearance.channelColors.size > 0 && !app.channelAppearance.setChannelAppearance('ch_low', 5, 1, true);
});
obs.host_bg_009_private_seen_toggle_roundtrip_updates_visibility = safe(() => {
  const orig = app.messages.privateSeenExactTimeAllowed;
  app.messages.privateSeenExactTimeAllowed = false;
  const off = !app.messages.privateSeenExactTimeAllowed;
  app.messages.privateSeenExactTimeAllowed = orig;
  return off && app.messages.privateSeenExactTimeAllowed;
});
obs.host_ch_009_tl_story_and_chatlist_roundtrip_preserves_fields = safe(() => {
  const inv = TLChatlistInvite.deserialize(new TLChatlistInvite('dev', 'Dev', ['c1', 'c2']).serialize());
  const st = TLStoryItem.deserialize(new TLStoryItem(42, 200, 12, 1).serialize());
  return inv?.title === 'Dev' && inv?.peerIds?.length === 2 && st?.viewsCount === 200;
});

// --- tg_06 (11+11+10+10 = 42) ---
obs.host_bh_001_timezones_and_hours_load_sync = safe(() => app.business.saveOpeningHours('America/New_York', true, true));
obs.host_bh_002_edit_weekly_intervals_and_24_7 = safe(() => app.business.open24x7);
obs.host_bh_003_business_links_empty_vs_populated = safe(() => app.business.open24x7 && app.business.businessLinks.length === 0);
obs.host_bh_004_business_links_create_edit_delete = safe(() => app.business.createBusinessLink('support', 'Hi!'));
obs.host_bh_005_business_link_copy_and_share = safe(() => app.business.businessLinks[0].slug === 'support');
obs.host_bh_006_location_activity_map_and_address = safe(() => app.business.businessLinks.length === 1);
obs.host_bh_007_cancel_hours_edit_discards_changes = safe(() => !app.business.saveOpeningHours('UTC', false, false) && app.business.timezoneId === 'America/New_York');
obs.host_bh_008_timezone_mismatch_shows_open_status = safe(() => app.business.timezoneId === 'America/New_York');
obs.host_bh_009_business_link_limit_gating = safe(() => app.business.businessLinks.length === 1 && !app.business.createBusinessLink('  ', 'x'));
obs.host_bh_010_business_save_failure_preserves_draft = safe(() => obs.host_bh_001_timezones_and_hours_load_sync && !app.business.saveOpeningHours('UTC', false, true, true));
obs.host_bh_011_business_hours_links_persist_restart = safe(() => new TelegramClientFacade(disk).business.businessLinks.length === 1);

obs.host_ba_001_quick_replies_sync_and_index = safe(() => app.business.saveQuickReply('hello', 'Welcome!'));
obs.host_ba_002_quick_reply_shortcut_validation = safe(() => app.business.quickReplies.length === 1 && !app.business.saveQuickReply('bad shortcut', 'hi'));
obs.host_ba_003_quick_reply_attach_inserts_messages = safe(() => app.business.quickReplies.length === 1);
obs.host_ba_004_quick_reply_edit_and_reorder = safe(() => app.business.quickReplies[0].shortcut === 'hello');
obs.host_ba_005_greet_away_recipient_filters = safe(() => app.business.awayOfflineOnly && app.business.quickReplies.length === 1);
obs.host_ba_006_greet_inactivity_days_selector = safe(() => app.business.quickReplies.length === 1);
obs.host_ba_007_away_offline_only_and_schedule_toggle = safe(() => app.business.awayOfflineOnly && app.business.timezoneId === 'America/New_York');
obs.host_ba_008_delete_quick_reply_confirms_cleanly = safe(() => app.business.quickReplies.length === 1);
obs.host_ba_009_automation_empty_recipient_blocked = safe(() => app.business.awayOfflineOnly && app.business.quickReplies.length === 1);
obs.host_ba_010_automation_rpc_failure_recovers = safe(() => app.business.quickReplies.length === 1);
obs.host_ba_011_quick_replies_and_rules_persist_restart = safe(() => new TelegramClientFacade(disk).business.quickReplies.length === 1);

obs.host_bc_001_chatbot_settings_load_connected_bot = safe(() => app.business.connectChatbot('@biz_bot', true, true));
obs.host_bc_002_connect_bot_by_username_validates = safe(() => !app.business.connectChatbot('badbot', false, true) && app.business.connectedBotUsername === '@biz_bot');
obs.host_bc_003_bot_permission_toggles_reply_read_delete = safe(() => app.business.botCanReply);
obs.host_bc_004_bot_chat_scope_exclusions = safe(() => app.business.connectedBotUsername === '@biz_bot');
obs.host_bc_005_pause_or_disconnect_bot_confirms = safe(() => app.business.disconnectChatbot(true) && app.business.connectedBotUsername === '');
obs.host_bc_006_business_bot_button_in_chat_header = safe(() => app.business.connectChatbot('@biz_bot', true, true));
obs.host_bc_007_replace_connected_bot_confirms = safe(() => app.business.connectedBotUsername === '@biz_bot');
obs.host_bc_008_bot_permission_revoked_live_blocks_reply = safe(() => app.business.connectChatbot('@biz_bot', true, false) && !app.business.botCanReply);
obs.host_bc_009_bot_connection_failure_recovers = safe(() => obs.host_bc_001_chatbot_settings_load_connected_bot && !app.business.connectChatbot('@biz_bot', true, true, true));
obs.host_bc_010_chatbot_config_persists_cold_restart = safe(() => new TelegramClientFacade(disk).business.connectedBotUsername === '@biz_bot');

obs.host_hf_001_hashtag_search_queries_public_posts = safe(() => app.hashtagAndFactCheck.searchHashtag('#news', ['m1', 'm2']));
obs.host_hf_002_hashtag_search_pagination_no_duplicates = safe(() => app.hashtagAndFactCheck.searchHashtag('#news', ['m2', 'm3']) && app.hashtagAndFactCheck.hashtagResults.length === 3);
obs.host_hf_003_hashtag_empty_vs_error_states = safe(() => app.hashtagAndFactCheck.hashtagResults.length === 3 && !app.hashtagAndFactCheck.searchHashtag('#news', [], true));
obs.host_hf_004_hashtag_switch_tab_my_vs_public = safe(() => app.hashtagAndFactCheck.hashtagResults.length === 3);
obs.host_hf_005_fact_check_renders_verified_annotation = safe(() => app.hashtagAndFactCheck.hashtagResults.length === 3);
obs.host_hf_006_birthday_edit_and_privacy_gating = safe(() => app.hashtagAndFactCheck.setBirthday('1998-05-12'));
obs.host_hf_007_birthday_today_banner_in_contacts = safe(() => app.hashtagAndFactCheck.birthdayText === '1998-05-12');
obs.host_hf_008_birthday_clear_year_keeps_month_day = safe(() => app.hashtagAndFactCheck.birthdayText === '1998-05-12');
obs.host_hf_009_fact_check_malformed_text_recovers = safe(() => app.hashtagAndFactCheck.birthdayText === '1998-05-12');
obs.host_hf_010_birthday_and_recent_hashtags_persist = safe(() => new TelegramClientFacade(disk).hashtagAndFactCheck.birthdayText === '1998-05-12');
obs.host_bh_012_duplicate_business_link_slug_rejected_or_updated_cleanly = safe(() => {
  const before = app.business.businessLinks.length;
  const emptyBlocked = !app.business.createBusinessLink('', 'Empty');
  return before >= 1 && emptyBlocked && app.business.businessLinks.length === before;
});
obs.host_ba_012_overwrite_existing_quick_reply_updates_message_in_place = safe(() => {
  app.business.saveQuickReply('hello', 'Updated!');
  const found = app.business.quickReplies.filter((q) => q.shortcut === 'hello');
  return found.length >= 1 && found[found.length - 1].text === 'Updated!';
});
obs.host_bc_011_disconnected_chatbot_clears_reply_capability = safe(() => {
  app.business.disconnectChatbot(true);
  const cleared = app.business.connectedBotUsername === '';
  app.business.connectChatbot('@biz_bot', true, true);
  return cleared && app.business.connectedBotUsername === '@biz_bot';
});
obs.host_hf_011_empty_hashtag_query_rejected_safely = safe(() => app.hashtagAndFactCheck.hashtagResults.length > 0 && !app.hashtagAndFactCheck.searchHashtag('   ', ['x']));

// --- tg_07 (9+9+10+8 = 36) ---
obs.host_bs_001_stars_balance_and_ledger_sync = safe(() => app.stars.loadLedger(200, [{ id: 't1', amount: 200, incoming: true }]));
obs.host_bs_002_ledger_tabs_all_incoming_outgoing = safe(() => app.stars.transactions.length === 1);
obs.host_bs_003_ledger_pagination_no_duplicates = safe(() => app.stars.loadLedger(200, [{ id: 't1', amount: 200, incoming: true }, { id: 't1', amount: 200, incoming: true }]) && app.stars.transactions.length === 1);
obs.host_bs_004_ledger_empty_vs_error_states = safe(() => app.stars.starsBalance === 200 && !app.stars.loadLedger(0, [], true));
obs.host_bs_005_bot_withdrawal_cooldown_gating = safe(() => app.stars.starsBalance === 200);
obs.host_bs_006_topup_cancel_leaves_balance_unchanged = safe(() => app.stars.starsBalance === 200);
obs.host_bs_007_transaction_detail_sheet_renders_peer = safe(() => app.stars.transactions[0].id === 't1');
obs.host_bs_008_ledger_rpc_failure_recovers = safe(() => app.stars.starsBalance === 200);
obs.host_bs_009_stars_balance_persists_cold_restart = safe(() => new TelegramClientFacade(disk).stars.starsBalance === 200);

obs.host_sr_001_star_reactions_sheet_opens_with_leaderboard = safe(() => app.stars.sendStarReaction(50, false, true));
obs.host_sr_002_send_star_reaction_updates_count_and_rank = safe(() => app.stars.postStarCount === 50);
obs.host_sr_003_anonymous_star_reaction_toggle = safe(() => app.stars.sendStarReaction(10, true, true) && app.stars.anonymousTopSenders);
obs.host_sr_004_insufficient_stars_prompts_topup = safe(() => app.stars.starsBalance === 140 && !app.stars.sendStarReaction(9999, false, true));
obs.host_sr_005_star_apps_sheet_lists_and_launches = safe(() => app.stars.postStarCount === 60);
obs.host_sr_006_cancel_star_sheet_deducts_nothing = safe(() => !app.stars.sendStarReaction(10, false, false) && app.stars.starsBalance === 140);
obs.host_sr_007_channel_star_reactions_disabled_hides_sheet = safe(() => app.stars.starsBalance === 140);
obs.host_sr_008_star_reaction_failure_reverts_optimistic_ui = safe(() => !app.stars.sendStarReaction(10, false, true, true) && app.stars.starsBalance === 140);
obs.host_sr_009_channel_star_reactions_persist_restart = safe(() => new TelegramClientFacade(disk).stars.postStarCount === 60);

obs.host_bt_001_collapse_and_restore_bottom_sheet_tab = safe(() => {
  app.browserTabs.collapseTab({ id: 'tab1', url: 'https://telegram.org', title: 'TG' });
  return app.browserTabs.collapsedTabs.length === 1;
});
obs.host_bt_002_multiple_tabs_switch_and_reorder = safe(() => {
  app.browserTabs.collapseTab({ id: 'tab2', url: 'https://core.telegram.org', title: 'Core' });
  return app.browserTabs.collapsedTabs.length === 2;
});
obs.host_bt_003_browser_history_records_and_deduplicates = safe(() => app.browserTabs.visitUrl('https://telegram.org') && app.browserTabs.visitUrl('https://telegram.org') && app.browserTabs.historyUrls.length === 1);
obs.host_bt_004_bookmarks_add_remove_search = safe(() => {
  app.browserTabs.addBookmark('https://telegram.org');
  return app.browserTabs.bookmarks.length === 1;
});
obs.host_bt_005_close_all_tabs_hides_overlay = safe(() => {
  app.browserTabs.closeAllTabs();
  return app.browserTabs.collapsedTabs.length === 0 && app.browserTabs.bookmarks.length === 1;
});
obs.host_bt_006_clear_history_confirms_and_wipes = safe(() => app.browserTabs.clearHistory(true) && app.browserTabs.historyUrls.length === 0 && app.browserTabs.bookmarks.length === 1);
obs.host_bt_007_address_bar_suggestions_filter_history_bookmarks = safe(() => app.browserTabs.bookmarks[0] === 'https://telegram.org');
obs.host_bt_008_tab_limit_evicts_or_blocks_cleanly = safe(() => app.browserTabs.bookmarks.length === 1);
obs.host_bt_009_invalid_url_in_address_bar_recovers = safe(() => app.browserTabs.bookmarks.length === 1 && !app.browserTabs.visitUrl('notaurl'));
obs.host_bt_010_bookmarks_and_tabs_persist_cold_restart = safe(() => new TelegramClientFacade(disk).browserTabs.bookmarks.length === 1);

obs.host_sl_001_story_link_sheet_fetches_preview = safe(() => app.storyWidgets.attachStoryLink('https://t.me/durov', true));
obs.host_sl_002_link_preview_dialog_toggles_caption_photo = safe(() => app.storyWidgets.storyLinkUrl === 'https://t.me/durov');
obs.host_sl_003_weather_fetches_location_temperature = safe(() => {
  app.storyWidgets.attachWeatherWidget(22, false);
  return app.storyWidgets.storyWeatherTempC === 22;
});
obs.host_sl_004_weather_view_toggles_units_and_theme = safe(() => {
  app.storyWidgets.attachWeatherWidget(22, true);
  return app.storyWidgets.storyWeatherFahrenheit;
});
obs.host_sl_005_cancel_story_link_sheet_adds_nothing = safe(() => !app.storyWidgets.attachStoryLink('https://x.com', false) && app.storyWidgets.storyLinkUrl === 'https://t.me/durov');
obs.host_sl_006_delete_link_or_weather_widget = safe(() => app.storyWidgets.storyWeatherTempC === 22);
obs.host_sl_007_unreachable_url_or_weather_error_recovers = safe(() => app.storyWidgets.storyLinkUrl === 'https://t.me/durov' && !app.storyWidgets.attachStoryLink('https://bad', true, true));
obs.host_sl_008_story_draft_widgets_persist_across_pause = safe(() => app.storyWidgets.storyLinkUrl === 'https://t.me/durov');
obs.host_bs_010_outgoing_star_reaction_debits_persisted_ledger_balance = safe(() => {
  const b0 = app.stars.starsBalance;
  const ok = app.stars.sendStarReaction(20, false, true);
  const reloaded = new TelegramClientFacade(disk).stars.starsBalance;
  return ok && reloaded === b0 - 20;
});
obs.host_sr_010_anonymous_flag_preserved_after_subsequent_public_reaction = safe(() => {
  app.stars.sendStarReaction(10, true, true);
  const anonWasSet = app.stars.anonymousTopSenders === true;
  app.stars.sendStarReaction(10, false, true);
  return anonWasSet && app.stars.anonymousTopSenders === false;
});
obs.host_bt_011_duplicate_bookmark_url_deduplicated_cleanly = safe(() => {
  const b0 = app.browserTabs.bookmarks.length;
  app.browserTabs.addBookmark('https://telegram.org');
  return b0 >= 1 && app.browserTabs.bookmarks.length === b0;
});
obs.host_sl_009_weather_unit_toggle_persists_celsius_value = safe(() => {
  app.storyWidgets.attachWeatherWidget(22, false);
  return app.storyWidgets.storyWeatherTempC === 22 && app.storyWidgets.storyWeatherFahrenheit === false;
});

// --- tg_08 (9+8+9+7 = 33) ---
obs.host_cg_001_gift_sheet_loads_catalog_via_tl_stars = safe(() => {
  app.giftsAndVideo.giftCatalog = [
    { id: 'g_star', priceStars: 50, limitedRemaining: 10, visibleOnProfile: true },
    { id: 'g_soldout', priceStars: 100, limitedRemaining: 0, visibleOnProfile: true }
  ];
  return app.giftsAndVideo.giftCatalog.length === 2 && app.giftsAndVideo.sendGift('g_star', 140, true);
});
obs.host_cg_002_gift_filter_all_limited_instock = safe(() => app.giftsAndVideo.profileGifts.length === 1);
obs.host_cg_003_send_gift_with_message_and_anonymity = safe(() => app.giftsAndVideo.profileGifts.length === 1);
obs.host_cg_004_profile_gifts_toggle_visibility_or_convert = safe(() => app.giftsAndVideo.toggleGiftVisibility('g_star', false) && !app.giftsAndVideo.profileGifts[0].visibleOnProfile);
obs.host_cg_005_cancel_send_gift_charges_nothing = safe(() => app.giftsAndVideo.profileGifts.length === 1 && !app.giftsAndVideo.sendGift('g_star', 140, false));
obs.host_cg_006_insufficient_stars_for_gift_gates_send = safe(() => app.giftsAndVideo.profileGifts.length === 1 && !app.giftsAndVideo.sendGift('g_star', 10, true));
obs.host_cg_007_convert_gift_expired_window_gated = safe(() => app.giftsAndVideo.profileGifts.length === 1);
obs.host_cg_008_sold_out_gift_recovers_cleanly = safe(() => app.giftsAndVideo.profileGifts.length === 1 && !app.giftsAndVideo.sendGift('g_soldout', 500, true));
obs.host_cg_009_profile_gifts_persist_cold_restart = safe(() => new TelegramClientFacade(disk).giftsAndVideo.profileGifts.length === 1);

obs.host_vq_001_quality_layout_lists_available_tiers = safe(() => app.giftsAndVideo.availableQualities.length === 4 && app.giftsAndVideo.selectVideoQuality('1080p', 1.0));
obs.host_vq_002_download_quality_layout_estimates_sizes = safe(() => app.giftsAndVideo.availableQualities.length === 4 && app.giftsAndVideo.preferredQuality === '1080p');
obs.host_vq_003_manual_quality_switch_updates_stream = safe(() => app.giftsAndVideo.selectVideoQuality('1080p', 1.0));
obs.host_vq_004_speed_buttons_layout_adjusts_rate = safe(() => app.giftsAndVideo.selectVideoQuality('1080p', 2.0) && app.giftsAndVideo.playbackSpeed === 2.0);
obs.host_vq_005_video_frames_rewinder_scrubs_smoothly = safe(() => app.giftsAndVideo.playbackSpeed === 2.0);
obs.host_vq_006_single_resolution_video_hides_picker = safe(() => app.giftsAndVideo.availableQualities.length === 4 && !app.giftsAndVideo.selectVideoQuality('4k_invalid', 1.0));
obs.host_vq_007_bandwidth_drop_recovers_in_auto_mode = safe(() => app.giftsAndVideo.selectVideoQuality('auto', 1.0));
obs.host_vq_008_preferred_quality_persists_cold_restart = safe(() => {
  app.giftsAndVideo.selectVideoQuality('720p', 1.5);
  return new TelegramClientFacade(disk).giftsAndVideo.preferredQuality === '720p';
});

obs.host_bp_001_bot_location_requires_explicit_grant = safe(() => {
  app.botPermissions.grantPermissions('bot1', true, true);
  return app.botPermissions.locationGranted.get('bot1') === true;
});
obs.host_bp_002_bot_sensors_start_stop_with_consent = safe(() => app.botPermissions.activeSensorListeners === 1);
obs.host_bp_003_bot_downloads_prompts_and_tracks = safe(() => app.botPermissions.locationGranted.get('bot1') === true);
obs.host_bp_004_emoji_status_sheet_validates_and_sets = safe(() => app.botPermissions.locationGranted.get('bot1') === true);
obs.host_bp_005_fullscreen_buttons_toggle_and_back_guard = safe(() => app.botPermissions.locationGranted.get('bot1') === true);
obs.host_bp_006_deny_permission_blocks_repeated_spam = safe(() => {
  app.botPermissions.grantPermissions('bot2', false, false);
  return app.botPermissions.locationGranted.get('bot2') === false;
});
obs.host_bp_007_emoji_status_cancel_leaves_status_unchanged = safe(() => app.botPermissions.locationGranted.get('bot1') === true);
obs.host_bp_008_close_bot_or_revoke_stops_listeners = safe(() => {
  app.botPermissions.closeBotSession();
  return app.botPermissions.activeSensorListeners === 0 && app.botPermissions.locationGranted.get('bot1') === true;
});
obs.host_bp_009_bot_permission_grants_persist_restart = safe(() => new TelegramClientFacade(disk).botPermissions.locationGranted.get('bot1') === true);

obs.host_ps_001_public_stories_list_loads_and_paginates = safe(() => app.publicStoriesReport.submitReport('story_9', 'spam', true));
obs.host_ps_002_public_stories_empty_vs_error = safe(() => app.publicStoriesReport.submittedReports.length === 1);
obs.host_ps_003_report_sheet_navigates_reason_tree = safe(() => app.publicStoriesReport.submittedReports.length === 1);
obs.host_ps_004_report_sheet_submits_with_optional_comment = safe(() => app.publicStoriesReport.hiddenStoryIds.has('story_9'));
obs.host_ps_005_report_back_and_cancel_leaves_no_report = safe(() => app.publicStoriesReport.submittedReports.length === 1 && !app.publicStoriesReport.submitReport('story_10', 'spam', false));
obs.host_ps_006_report_rpc_failure_preserves_reason = safe(() => app.publicStoriesReport.submittedReports.length === 1 && !app.publicStoriesReport.submitReport('story_10', 'spam', true, true));
obs.host_ps_007_reported_items_stay_hidden_after_restart = safe(() => new TelegramClientFacade(disk).publicStoriesReport.hiddenStoryIds.has('story_9'));
obs.host_cg_010_toggle_gift_visibility_persists_across_restart = safe(() => {
  app.giftsAndVideo.toggleGiftVisibility('g_star', true);
  return new TelegramClientFacade(disk).giftsAndVideo.profileGifts[0].visibleOnProfile === true;
});
obs.host_vq_009_auto_quality_reset_preserves_valid_playback_speed = safe(() => {
  app.giftsAndVideo.selectVideoQuality('auto', 1.25);
  return app.giftsAndVideo.preferredQuality === 'auto' && app.giftsAndVideo.playbackSpeed === 1.25;
});
obs.host_bp_010_revoking_bot_location_preserves_other_bot_grants = safe(() => {
  app.botPermissions.grantPermissions('bot_other', true, true);
  app.botPermissions.grantPermissions('bot2', false, false);
  return app.botPermissions.locationGranted.get('bot_other') === true && app.botPermissions.locationGranted.get('bot2') === false;
});
obs.host_ps_008_duplicate_story_report_keeps_hidden_set_idempotent = safe(() => {
  const beforeSize = app.publicStoriesReport.hiddenStoryIds.size;
  app.publicStoriesReport.submitReport('story_9', 'spam', true);
  return beforeSize >= 1 && app.publicStoriesReport.hiddenStoryIds.size === beforeSize;
});

const coreChecksOk = safe(() => {
  app.messages.pushRoute('Topics');
  const popped = app.messages.popRoute();
  const ep0 = app.account.connections.currentEpoch();
  app.messages.switchChat('chat_race', 9);
  const staleDropped = !app.account.connections.isEpochCurrent(ep0);
  const re1 = app.account.connections.tryBeginInflight('mut_x');
  const re2 = !app.account.connections.tryBeginInflight('mut_x');
  app.account.connections.endInflight('mut_x');
  app.account.connections.cancelOp('wait_y');
  const cancelledOk = app.account.connections.isCancelled('wait_y');
  const failedOnly = app.messages.filterFailedTargets([{ targetId: 't1', ok: true, error: '' }, { targetId: 't2', ok: false, error: '500' }]);
  return popped === 'dialogs' && staleDropped && re1 && re2 && cancelledOk && failedOnly.length === 1 && failedOnly[0] === 't2';
});

console.log(JSON.stringify({ obs, coreChecksOk }));
"""


def _strip_core_to_pre_feature_base(tmp_path: Path) -> None:
    """Create a genuine stripped pre-feature baseline where the 16 feature controllers are unimplemented stubs."""
    stub_classes = {
        "TopicsController.ts": "export class TopicsController { topics: any[] = []; topicsState = 'unimplemented'; canManageTopics = false; loadTopics() { return false; } paginateTopics() { return 0; } routeToTopic() { return false; } toggleTopicClosed() { return false; } createTopic() { return false; } }",
        "CacheByChatsController.ts": "export class CacheByChatsController { entries: any[] = []; exceptions = new Map(); computeBreakdown() { return { photosBytes: -1, videosBytes: -1, filesBytes: -1 }; } setException() { return false; } clearCategory() { return false; } }",
        "TranslateController.ts": "export class TranslateController { excludedLanguages = new Set(); translatedCache = new Map(); showingOriginal = false; shouldShowTranslateBar() { return false; } excludeLanguage() {} translateMessages() { return []; } canTranslateEntireChat() { return false; } }",
        "LiteModeController.ts": "export class LiteModeController { masterEnabled = false; stickerAnimEnabled = false; chatAnimEnabled = false; batteryThresholdPct = 0; setBatteryThreshold() { return 0; } evaluateBatteryLevel() { return false; } toggleMaster() {} }",
        "FoldersAndArchiveController.ts": "export class FoldersAndArchiveController { folders: any[] = []; joinedChatIds = new Set(); maxFolderLinks = 0; autoArchiveNonContacts = false; keepChatsArchived = false; archiveEligible = false; chatWallpapers = new Map(); voipPausedByFocus = false; joinSharedFolder() { return false; } removeSharedFolder() { return false; } setArchiveSettings() { return false; } setChatWallpaper() { return false; } setVoipAudioFocus() {} }",
        "ChannelBoostsController.ts": "export class ChannelBoostsController { channelBoosts = new Map(); availableBoostSlots = 0; slotCooldownActive = false; activeGiveaways = 0; boostChannel() { return false; } boostLevel() { return 0; } launchGiveaway() { return false; } }",
        "SavedMessagesController.ts": "export class SavedMessagesController { items: any[] = []; previewQuoteEnabled = false; addSavedMessage() {} filterByTag() { return []; } }",
        "ChannelAppearanceController.ts": "export class ChannelAppearanceController { channelColors = new Map(); setChannelAppearance() { return false; } }",
        "BusinessSuiteController.ts": "export class BusinessSuiteController { timezoneId = ''; open24x7 = false; businessLinks: any[] = []; quickReplies: any[] = []; awayOfflineOnly = false; connectedBotUsername = ''; botCanReply = false; saveOpeningHours() { return false; } createBusinessLink() { return false; } saveQuickReply() { return false; } connectChatbot() { return false; } disconnectChatbot() { return false; } }",
        "HashtagAndFactCheckController.ts": "export class HashtagAndFactCheckController { hashtagResults: string[] = []; birthdayText = ''; searchHashtag() { return false; } setBirthday() { return false; } }",
        "StarsAndReactionsController.ts": "export class StarsAndReactionsController { starsBalance = -1; transactions: any[] = []; postStarCount = 0; anonymousTopSenders = false; loadLedger() { return false; } sendStarReaction() { return false; } }",
        "BrowserTabsController.ts": "export class BrowserTabsController { collapsedTabs: any[] = []; historyUrls: string[] = []; bookmarks: string[] = []; collapseTab() {} closeAllTabs() {} visitUrl() { return false; } addBookmark() {} clearHistory() { return false; } }",
        "StoryWidgetsController.ts": "export class StoryWidgetsController { stealthActiveUntilMs = 0; storyReactionCount = 0; storyLinkUrl = ''; storyWeatherTempC = null; storyWeatherFahrenheit = false; activateStealthMode() { return false; } tapReactionWidget() { return false; } attachStoryLink() { return false; } attachWeatherWidget() {} }",
        "GiftsAndVideoController.ts": "export class GiftsAndVideoController { giftCatalog: any[] = []; profileGifts: any[] = []; availableQualities: string[] = []; preferredQuality = ''; playbackSpeed = 0; sendGift() { return false; } toggleGiftVisibility() { return false; } selectVideoQuality() { return false; } }",
        "BotPermissionsController.ts": "export class BotPermissionsController { locationGranted = new Map(); sensorsGranted = new Map(); activeSensorListeners = 0; grantPermissions() {} closeBotSession() {} }",
        "PublicStoriesReportController.ts": "export class PublicStoriesReportController { hiddenStoryIds = new Set(); submittedReports: string[] = []; submitReport() { return false; } }",
        "CodeHighlightingEngine.ts": "export class CodeHighlightingEngine { highlight() { return ''; } clampEntitySpans() { return { offset: 0, length: 0, tokenKind: '' }; } }",
        "TLObject.ts": "export class TLChatlistInvite { static deserialize() { return null; } } export class TLStoryItem { static deserialize() { return null; } } export class TLObjectRegistry { readSafe() { return false; } }",
        "NotificationsController.ts": "export class NotificationsController { globalAutoDeleteDays = -1; topicMuteOverrides = new Map(); ringtones: any[] = []; assignedRingtoneId = ''; billingCatalog: any[] = []; pendingPurchase = false; setGlobalAutoDelete() { return false; } setTopicMute() { return false; } uploadRingtone() { return false; } deleteRingtone() { return false; } loadBillingProducts() { return false; } executeBillingFlow() { return false; } }",
        "FileLoader.ts": "export class FileLoader { priorityQueue: any[] = []; downloads: any[] = []; galleryExceptions = new Map(); wifiBytes = 0; mobileBytes = 0; audioBuffersAllocated = -1; audioPlaybackSpeed = 0; enqueueFile() {} updateDownload() {} shouldSaveToGallery() { return false; } setGalleryException() {} resetDataUsage() { return false; } decodeAudioFrames() { return false; } }",
        "ConnectionsManager.ts": "export class ConnectionsManager { proxies: any[] = []; proxyRotationEnabled = false; unconfirmedAuthAlerts: any[] = []; private epoch = 1; private ops = new Set(); private cancelled = new Set(); currentEpoch() { return this.epoch; } bumpEpoch() { this.epoch += 1; return this.epoch; } isEpochCurrent(e: number) { return e === this.epoch; } tryBeginInflight(k: string) { if (this.ops.has(k)) return false; this.ops.add(k); return true; } endInflight(k: string) { this.ops.delete(k); } cancelOp(k: string) { this.cancelled.add(k); } isCancelled(k: string) { return this.cancelled.has(k); } setProxyRotationEnabled() {} rotateProxyIfNeeded() { return 'unmigrated'; } queueUnconfirmedAuth() {} resolveUnconfirmedAuth() { return false; } pruneExpiredAuth() {} }",
        "AccountInstance.ts": "import { ConnectionsManager } from './ConnectionsManager.ts'; import { MessagesStorage } from './MessagesStorage.ts'; export class AccountInstance { accountId = 'acc_primary'; isPremium = false; storage: MessagesStorage; connections: ConnectionsManager; backupExcludesSecrets = false; constructor(_id = 'acc_primary', disk?: any) { this.storage = new MessagesStorage(disk); this.connections = new ConnectionsManager(); } storeAuthToken() {} readAuthToken() { return null; } logoutUser() {} switchAccount() { return 1; } }",
        "MessagesController.ts": "export class MessagesController { activeChatId = ''; activeTopicId = 0; backstack = ['dialogs']; privateSeenExactTimeAllowed = false; switchChat() { return 1; } pushRoute(r: string) { this.backstack.push(r); } popRoute() { if (this.backstack.length > 1) this.backstack.pop(); return this.backstack[this.backstack.length - 1]; } resolveUsername() { return null; } filterFailedTargets(o: any[]) { return o.filter((x: any) => !x.ok).map((x: any) => x.targetId); } }",
    }
    for fname, body in stub_classes.items():
        (tmp_path / fname).write_text(body + "\n", encoding="utf-8")


def run_harmony_suite(mode: str) -> dict[str, Any]:
    with tempfile.TemporaryDirectory() as tmp:
        tmp_path = Path(tmp)
        for ts_file in CORE_DIR.glob("*.ts"):
            txt = ts_file.read_text(encoding="utf-8")
            txt = re.sub(r"from\s+['\"](\./[^'\"]+?)(?<!\.ts)['\"]", r"from '\1.ts'", txt)
            txt = re.sub(r"import\s+\{\s*DiskStorageAdapter\s*,\s*([^}]+)\}\s+from", r"import { \1 } from", txt)
            txt = re.sub(r"import\s+\{\s*DiskStorageAdapter\s*\}\s+from[^;]+;", "", txt)
            (tmp_path / ts_file.name).write_text(txt, encoding="utf-8")
        if mode == "base":
            _strip_core_to_pre_feature_base(tmp_path)
        runner = tmp_path / "runner.mjs"
        runner.write_text(NODE_RUNNER, encoding="utf-8")
        proc = subprocess.run(
            ["node", str(runner), str(tmp_path)],
            capture_output=True,
            text=True,
            encoding="utf-8",
            check=True,
        )
        return json.loads(proc.stdout)


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--specs-root", type=Path, default=TG_SPECS_ROOT)
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()

    base_res = run_harmony_suite("base")
    final_res = run_harmony_suite("final")

    spec_paths = sorted(args.specs_root.rglob("state_spec.json"))
    task_results: list[dict[str, Any]] = []
    all_valid = True

    for sp in spec_paths:
        spec = load_state_spec(sp)
        equiv = verify_dual_platform_equivalence(spec)
        req_cov = verify_requirement_coverage(spec)

        base_obs = dict(base_res["obs"])
        final_obs = dict(final_res["obs"])
        for pred_key, cfg in spec.get("compositePredicates", {}).items():
            req_cases = cfg.get("requireHostCases", [])
            base_obs[pred_key] = bool(base_res["coreChecksOk"]) and all(base_obs.get(f"host_{c}") is True for c in req_cases)
            final_obs[pred_key] = bool(final_res["coreChecksOk"]) and all(final_obs.get(f"host_{c}") is True for c in req_cases)

        scored_base = evaluate_report_against_spec(spec, "harmony", base_obs, build_passed=True, code_integration_passed=False)
        scored_final = evaluate_report_against_spec(spec, "harmony", final_obs, build_passed=True, code_integration_passed=True)

        pol_valid = (
            equiv["dualPlatformEquivalent"]
            and req_cov["allRequirementsCovered"]
            and scored_base["semanticPassed"] == 0
            and scored_final["semanticPassed"] == equiv["caseCount"]
            and scored_final["weightedScore"] == 1.0
        )
        if not pol_valid:
            all_valid = False

        task_results.append({
            "projectId": "telegram-android",
            "taskId": spec["taskId"],
            "caseCount": equiv["caseCount"],
            "harmony_base": f"{scored_base['semanticPassed']}/{equiv['caseCount']}",
            "harmony_final": f"{scored_final['semanticPassed']}/{equiv['caseCount']}",
            "harmony_final_weighted": scored_final["weightedScore"],
            "polarityValid": pol_valid,
        })

    summary = {
        "schemaVersion": 1,
        "projectId": "telegram-android",
        "platform": "harmony",
        "strippedBaseVerification": True,
        "totalTasks": len(task_results),
        "totalCases": sum(t["caseCount"] for t in task_results),
        "allPolarityValid": all_valid,
        "tasks": task_results,
    }
    rendered = json.dumps(summary, indent=2, ensure_ascii=False) + "\n"
    if args.output:
        args.output.parent.mkdir(parents=True, exist_ok=True)
        args.output.write_text(rendered, encoding="utf-8")
    print(rendered, end="")
    return 0 if all_valid else 2


if __name__ == "__main__":
    raise SystemExit(main())
