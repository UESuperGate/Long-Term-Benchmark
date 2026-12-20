import {
  EX_GALLERY_MESSAGES_ENABLED,
  EX_JOIN_ROOM_BY_ADDRESS_ENABLED,
  EX_LIVE_LOCATION_ENABLED,
  EX_MEDIA_UPLOAD_QUALITY_ENABLED,
  EX_MULTI_SELECT_POLLS_ENABLED,
  EX_RECENT_SEARCH_HISTORY_ENABLED,
  EX_REPORT_ROOM_ENABLED,
  EX_ROOM_UPGRADE_NAVIGATION_ENABLED,
  EX_SPACES_LIFECYCLE_ENABLED,
  EX_THREADS_ENABLED,
  EX_TIMELINE_PROTECTION_ENABLED,
  EX_USER_STATUS_ENABLED,
  EX_USER_VERIFICATION_ENABLED,
} from './ElementBenchProfile';
import { GalleryMessagesStore } from './GalleryMessagesStore';
import { JoinRoomByAddressStore } from './JoinRoomByAddress';
import { LiveLocationStore } from './LiveLocationStore';
import { MediaUploadQualityStore } from './MediaUploadQuality';
import { MultiSelectPollsStore } from './MultiSelectPolls';
import { RecentSearchHistoryStore } from './RecentSearchHistory';
import { ReportRoomStore } from './ReportRoom';
import { RoomUpgradeNavigationStore } from './RoomUpgradeNavigation';
import { SpacesLifecycleStore } from './SpacesLifecycle';
import { ThreadsStore } from './ThreadsStore';
import { TimelineProtectionRichEventsStore } from './TimelineProtectionRichEvents';
import { UserStatusStore } from './UserStatusStore';
import { UserVerificationStore } from './UserVerification';

export interface ElementBenchActionResult {
  taskKey: string;
  enabled: boolean;
  statusTag: string;
  summary: string;
}

export function runExUserStatusBench(): ElementBenchActionResult {
  const store = new UserStatusStore(EX_USER_STATUS_ENABLED, { support: 'supported', surface: 'settings' });
  if (!EX_USER_STATUS_ENABLED) {
    try {
      store.deriveUi();
    } catch (_err) {
      return { taskKey: '01_user_status', enabled: false, statusTag: 'BASE_LEGACY', summary: 'v26.07.0 base (user status absent)' };
    }
  }
  store.dispatch('select_predefined_status(focus_time)');
  const next = store.dispatch('sdk_set_user_status_success');
  const ui = store.deriveUi();
  return {
    taskKey: '01_user_status',
    enabled: true,
    statusTag: 'FINAL_ACTIVE',
    summary: 'UserStatus own=' + String(next['own_status']) + ' visible=' + String(ui.visible.length),
  };
}

export function runExGalleryMessagesBench(): ElementBenchActionResult {
  const store = new GalleryMessagesStore(EX_GALLERY_MESSAGES_ENABLED, { item_count: 3, validation: 'valid' });
  if (!EX_GALLERY_MESSAGES_ENABLED) {
    try {
      store.deriveUi();
    } catch (_err) {
      return { taskKey: '02_gallery_messages', enabled: false, statusTag: 'BASE_LEGACY', summary: 'v26.06.1 base (gallery messages absent)' };
    }
  }
  const st = store.dispatch('gallery_item_click(index=1)');
  store.dispatch('share_gallery_event');
  const ui = store.deriveUi();
  return {
    taskKey: '02_gallery_messages',
    enabled: true,
    statusTag: 'FINAL_ACTIVE',
    summary: 'Gallery viewer=' + String(st['viewer']) + ' idx=' + String(st['selected_index']) + ' uiVisible=' + String(ui.visible.length),
  };
}

export function runExTimelineProtectionBench(): ElementBenchActionResult {
  const store = new TimelineProtectionRichEventsStore(EX_TIMELINE_PROTECTION_ENABLED, {
    event_content: 'active_call',
    participant_count: 1,
  });
  if (!EX_TIMELINE_PROTECTION_ENABLED) {
    try {
      store.deriveUi();
    } catch (_err) {
      return { taskKey: '03_timeline_protection_rich_events', enabled: false, statusTag: 'BASE_LEGACY', summary: 'v26.07.1 base (rich timeline protection absent)' };
    }
  }
  store.dispatch('join_active_call');
  const st = store.dispatch('active_call_members_updated(count=3)');
  const ui = store.deriveUi();
  return {
    taskKey: '03_timeline_protection_rich_events',
    enabled: true,
    statusTag: 'FINAL_ACTIVE',
    summary: 'TimelineCall state=' + String(st['call_state']) + ' members=' + String(st['participant_count']) + ' ui=' + String(ui.visible.length),
  };
}

export function runExLiveLocationBench(): ElementBenchActionResult {
  const store = new LiveLocationStore(EX_LIVE_LOCATION_ENABLED, { surface: 'room_timeline', map: 'opened_no_location' });
  if (!EX_LIVE_LOCATION_ENABLED) {
    try {
      store.deriveUi();
    } catch (_err) {
      return { taskKey: '04_live_location', enabled: false, statusTag: 'BASE_LEGACY', summary: 'v26.04.0 base (live location sharing absent)' };
    }
  }
  store.dispatch('sdk_start_live_location_success');
  const st = store.dispatch('live_location_update(lat=37.77,lon=-122.41)');
  store.deriveUi();
  return {
    taskKey: '04_live_location',
    enabled: true,
    statusTag: 'FINAL_ACTIVE',
    summary: 'LiveLocation session=' + String(st['live_session']) + ' map=' + String(st['map']),
  };
}

export function runExMultiSelectPollsBench(): ElementBenchActionResult {
  const store = new MultiSelectPollsStore(EX_MULTI_SELECT_POLLS_ENABLED, { answers: ['Opt A', 'Opt B', 'Opt C'] });
  if (!EX_MULTI_SELECT_POLLS_ENABLED) {
    try {
      store.dispatch({ name: 'open_editor' });
    } catch (_err) {
      return { taskKey: '06_multi_select_polls', enabled: false, statusTag: 'BASE_LEGACY', summary: 'v26.08.4 base (multi-select poll config absent)' };
    }
  }
  store.dispatch({ name: 'open_editor', mode: 'new' });
  const st = store.dispatch({ name: 'set_max_selections', value: 2 });
  return {
    taskKey: '06_multi_select_polls',
    enabled: true,
    statusTag: 'FINAL_ACTIVE',
    summary: 'MultiSelectPoll maxSelections=' + String(st['maxSelections']) + ' maxAllowed=' + String(st['maxAllowedSelections']),
  };
}

export function runExRecentSearchBench(): ElementBenchActionResult {
  const store = new RecentSearchHistoryStore(EX_RECENT_SEARCH_HISTORY_ENABLED, {
    persistedHistory: [{ type: 'query', term: 'matrix' }],
    query: 'e2ee',
  });
  if (!EX_RECENT_SEARCH_HISTORY_ENABLED) {
    try {
      store.dispatch({ name: 'open_search' });
    } catch (_err) {
      return { taskKey: '07_recent_search_history', enabled: false, statusTag: 'BASE_LEGACY', summary: 'v26.09.2 base (search history persistence absent)' };
    }
  }
  store.dispatch({ name: 'open_search' });
  const st = store.dispatch({ name: 'save_query_to_history' });
  return {
    taskKey: '07_recent_search_history',
    enabled: true,
    statusTag: 'FINAL_ACTIVE',
    summary: 'RecentSearch count=' + String(st['historyCount']) + ' persisted=' + String(st['persisted']),
  };
}

export function runExThreadsBench(): ElementBenchActionResult {
  const store = new ThreadsStore(EX_THREADS_ENABLED, {
    composerText: 'Reply in thread',
    roomTimeline: ['$e1', '$e2'],
  });
  if (!EX_THREADS_ENABLED) {
    try {
      store.dispatch({ name: 'open_thread', rootEventId: '$root1' });
    } catch (_err) {
      return { taskKey: '08_threads', enabled: false, statusTag: 'BASE_LEGACY', summary: 'v25.08.3 base (threads composer isolation absent)' };
    }
  }
  store.dispatch({ name: 'open_thread', rootEventId: '$root1' });
  const st = store.dispatch({ name: 'send_message' });
  return {
    taskKey: '08_threads',
    enabled: true,
    statusTag: 'FINAL_ACTIVE',
    summary: 'Threads mode=' + String(st['timelineMode']) + ' body=' + String(st['body']) + ' sendState=' + String(st['sendState']),
  };
}

export function runExSpacesLifecycleBench(): ElementBenchActionResult {
  const store = new SpacesLifecycleStore(EX_SPACES_LIFECYCLE_ENABLED, { children: [] });
  if (!EX_SPACES_LIFECYCLE_ENABLED) {
    try {
      store.dispatch({ name: 'open_space', spaceId: '!space1:example' });
    } catch (_err) {
      return { taskKey: '09_spaces_lifecycle', enabled: false, statusTag: 'BASE_LEGACY', summary: 'v25.08.4 base (spaces lifecycle absent)' };
    }
  }
  store.dispatch({ name: 'open_space', spaceId: '!space1:example' });
  const st = store.dispatch({ name: 'load_more', page: ['!roomA:example', '!roomB:example'] });
  const count = Array.isArray(st['children']) ? st['children'].length : 0;
  return {
    taskKey: '09_spaces_lifecycle',
    enabled: true,
    statusTag: 'FINAL_ACTIVE',
    summary: 'Spaces surface=' + String(st['surface']) + ' children=' + String(count),
  };
}

export function runExMediaUploadQualityBench(): ElementBenchActionResult {
  const store = new MediaUploadQualityStore(EX_MEDIA_UPLOAD_QUALITY_ENABLED, {
    width: 1920,
    height: 1080,
    durationMs: 5000,
    estimations: [
      { preset: 'high', canUpload: true },
      { preset: 'standard', canUpload: true },
      { preset: 'low', canUpload: true },
    ],
  });
  if (!EX_MEDIA_UPLOAD_QUALITY_ENABLED) {
    try {
      store.dispatch({ name: 'calculate_estimations' });
    } catch (_err) {
      return { taskKey: '10_media_upload_quality', enabled: false, statusTag: 'BASE_LEGACY', summary: 'v25.08.2 base (upload quality selector absent)' };
    }
  }
  store.dispatch({ name: 'calculate_estimations' });
  const st = store.dispatch({ name: 'select_video_preset', preset: 'standard' });
  return {
    taskKey: '10_media_upload_quality',
    enabled: true,
    statusTag: 'FINAL_ACTIVE',
    summary: 'MediaQuality preset=' + String(st['selectedPreset']) + ' sendable=' + String(st['sendable']),
  };
}

export function runExRoomUpgradeNavBench(): ElementBenchActionResult {
  const store = new RoomUpgradeNavigationStore(EX_ROOM_UPGRADE_NAVIGATION_ENABLED, {
    currentRoomId: '!old:example',
    successorRoomId: '!new:example',
  });
  if (!EX_ROOM_UPGRADE_NAVIGATION_ENABLED) {
    try {
      store.dispatch({ name: 'render_messages' });
    } catch (_err) {
      return { taskKey: '11_room_upgrade_navigation', enabled: false, statusTag: 'BASE_LEGACY', summary: 'v25.06.2 base (tombstone upgrade nav absent)' };
    }
  }
  store.dispatch({ name: 'render_messages' });
  const st = store.dispatch({ name: 'open_successor_room' });
  return {
    taskKey: '11_room_upgrade_navigation',
    enabled: true,
    statusTag: 'FINAL_ACTIVE',
    summary: 'RoomUpgrade roomId=' + String(st['roomId']) + ' nav=' + String(st['navigationState']),
  };
}

export function runExReportRoomBench(): ElementBenchActionResult {
  const store = new ReportRoomStore(EX_REPORT_ROOM_ENABLED, {
    roomId: '!abuse:example',
    leaveRoom: true,
    reportResult: 'success',
    leaveResult: 'success',
  });
  if (!EX_REPORT_ROOM_ENABLED) {
    try {
      store.dispatch({ name: 'render_report_form' });
    } catch (_err) {
      return { taskKey: '12_report_room', enabled: false, statusTag: 'BASE_LEGACY', summary: 'v25.04.3 base (report room flow absent)' };
    }
  }
  store.dispatch({ name: 'update_reason', reason: 'Spam messages' });
  const st = store.dispatch({ name: 'report' });
  return {
    taskKey: '12_report_room',
    enabled: true,
    statusTag: 'FINAL_ACTIVE',
    summary: 'ReportRoom action=' + String(st['reportAction']) + ' calls=' + String(st['reportCalls']),
  };
}

export function runExUserVerificationBench(): ElementBenchActionResult {
  const store = new UserVerificationStore(EX_USER_VERIFICATION_ENABLED, {
    profileUserId: '@alice:example',
  });
  if (!EX_USER_VERIFICATION_ENABLED) {
    try {
      store.dispatch({ name: 'verify_user_from_profile' });
    } catch (_err) {
      return { taskKey: '13_user_verification', enabled: false, statusTag: 'BASE_LEGACY', summary: 'v25.03.1 base (cross-user SAS verification absent)' };
    }
  }
  store.dispatch({ name: 'verify_user_from_profile' });
  const st = store.dispatch({ name: 'request_verification' });
  return {
    taskKey: '13_user_verification',
    enabled: true,
    statusTag: 'FINAL_ACTIVE',
    summary: 'UserVerify step=' + String(st['step']) + ' route=' + String(st['route']),
  };
}

export function runExJoinRoomByAddressBench(): ElementBenchActionResult {
  const store = new JoinRoomByAddressStore(EX_JOIN_ROOM_BY_ADDRESS_ENABLED, {
    roomId: '!room:example',
    servers: ['example'],
  });
  if (!EX_JOIN_ROOM_BY_ADDRESS_ENABLED) {
    try {
      store.dispatch({ name: 'select_join_by_address' });
    } catch (_err) {
      return { taskKey: '14_join_room_by_address', enabled: false, statusTag: 'BASE_LEGACY', summary: 'v25.02.0 base (join room by address absent)' };
    }
  }
  store.dispatch({ name: 'select_join_by_address' });
  store.dispatch({ name: 'update_address', value: '#general:example.org' });
  const st = store.dispatch({ name: 'debounce_elapsed' });
  return {
    taskKey: '14_join_room_by_address',
    enabled: true,
    statusTag: 'FINAL_ACTIVE',
    summary: 'JoinByAddr state=' + String(st['addressState']) + ' alias=' + String(st['alias']),
  };
}
