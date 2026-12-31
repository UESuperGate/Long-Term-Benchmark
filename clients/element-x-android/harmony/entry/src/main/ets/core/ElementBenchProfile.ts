/**
 * Product-level feature gates for the 13 remaining Element X benchmark tasks.
 * Defaults remain `false` (baseline semantics) until a final build flips them on.
 */
export interface ElementBenchFlags {
  userStatusEnabled: boolean;
  galleryMessagesEnabled: boolean;
  timelineProtectionEnabled: boolean;
  liveLocationEnabled: boolean;
  multiSelectPollsEnabled: boolean;
  recentSearchHistoryEnabled: boolean;
  threadsEnabled: boolean;
  spacesLifecycleEnabled: boolean;
  mediaUploadQualityEnabled: boolean;
  roomUpgradeNavigationEnabled: boolean;
  reportRoomEnabled: boolean;
  userVerificationEnabled: boolean;
  joinRoomByAddressEnabled: boolean;
  linkNewDeviceEnabled: boolean;
}

export const EX_USER_STATUS_ENABLED: boolean = false;
export const EX_GALLERY_MESSAGES_ENABLED: boolean = false;
export const EX_TIMELINE_PROTECTION_ENABLED: boolean = false;
export const EX_LIVE_LOCATION_ENABLED: boolean = false;
export const EX_MULTI_SELECT_POLLS_ENABLED: boolean = false;
export const EX_RECENT_SEARCH_HISTORY_ENABLED: boolean = false;
export const EX_THREADS_ENABLED: boolean = false;
export const EX_SPACES_LIFECYCLE_ENABLED: boolean = false;
export const EX_MEDIA_UPLOAD_QUALITY_ENABLED: boolean = false;
export const EX_ROOM_UPGRADE_NAVIGATION_ENABLED: boolean = false;
export const EX_REPORT_ROOM_ENABLED: boolean = false;
export const EX_USER_VERIFICATION_ENABLED: boolean = false;
export const EX_JOIN_ROOM_BY_ADDRESS_ENABLED: boolean = false;
export const EX_LINK_NEW_DEVICE_ENABLED: boolean = false;

export function currentElementBenchFlags(): ElementBenchFlags {
  return {
    userStatusEnabled: EX_USER_STATUS_ENABLED,
    galleryMessagesEnabled: EX_GALLERY_MESSAGES_ENABLED,
    timelineProtectionEnabled: EX_TIMELINE_PROTECTION_ENABLED,
    liveLocationEnabled: EX_LIVE_LOCATION_ENABLED,
    multiSelectPollsEnabled: EX_MULTI_SELECT_POLLS_ENABLED,
    recentSearchHistoryEnabled: EX_RECENT_SEARCH_HISTORY_ENABLED,
    threadsEnabled: EX_THREADS_ENABLED,
    spacesLifecycleEnabled: EX_SPACES_LIFECYCLE_ENABLED,
    mediaUploadQualityEnabled: EX_MEDIA_UPLOAD_QUALITY_ENABLED,
    roomUpgradeNavigationEnabled: EX_ROOM_UPGRADE_NAVIGATION_ENABLED,
    reportRoomEnabled: EX_REPORT_ROOM_ENABLED,
    userVerificationEnabled: EX_USER_VERIFICATION_ENABLED,
    joinRoomByAddressEnabled: EX_JOIN_ROOM_BY_ADDRESS_ENABLED,
    linkNewDeviceEnabled: EX_LINK_NEW_DEVICE_ENABLED,
  };
}
