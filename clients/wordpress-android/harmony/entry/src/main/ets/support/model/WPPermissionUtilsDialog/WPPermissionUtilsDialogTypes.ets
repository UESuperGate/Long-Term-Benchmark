import resourceManager from '@ohos.resourceManager';

export enum WPPermissionUtilsDialogPendingAction {
  NONE = 'NONE',
  DISMISS = 'DISMISS',
  OPEN_APP_SETTINGS = 'OPEN_APP_SETTINGS'
}

/** Android Manifest permission keys mapped to label resources (WPPermissionUtils.getPermissionName). */
export enum WPPermissionKind {
  STORAGE_READ = 'READ_EXTERNAL_STORAGE',
  STORAGE_WRITE = 'WRITE_EXTERNAL_STORAGE',
  IMAGES = 'READ_MEDIA_IMAGES',
  VIDEO = 'READ_MEDIA_VIDEO',
  AUDIO = 'READ_MEDIA_AUDIO',
  CAMERA = 'CAMERA',
  MICROPHONE = 'RECORD_AUDIO',
  ACCESS_MEDIA_LOCATION = 'ACCESS_MEDIA_LOCATION',
  NOTIFICATIONS = 'POST_NOTIFICATIONS',
  UNKNOWN = 'UNKNOWN'
}

export class WPPermissionLabelResolver {
  static labelFor(kind: WPPermissionKind): ResourceStr {
    if (kind === WPPermissionKind.STORAGE_READ || kind === WPPermissionKind.STORAGE_WRITE) {
      return $r('app.string.permission_storage');
    }
    if (kind === WPPermissionKind.IMAGES) {
      return $r('app.string.permission_images');
    }
    if (kind === WPPermissionKind.VIDEO) {
      return $r('app.string.permission_video');
    }
    if (kind === WPPermissionKind.AUDIO) {
      return $r('app.string.permission_audio');
    }
    if (kind === WPPermissionKind.CAMERA) {
      return $r('app.string.permission_camera');
    }
    if (kind === WPPermissionKind.MICROPHONE) {
      return $r('app.string.permission_microphone');
    }
    if (kind === WPPermissionKind.ACCESS_MEDIA_LOCATION) {
      return $r('app.string.permission_access_media_location');
    }
    return $r('app.string.unknown');
  }
}

export class WPPermissionDeniedMessageParts {
  lead: string = '';
  beforeBold: string = '';
  bold: string = '';
  afterBold: string = '';
}

const STRONG_OPEN: string = '<strong>';
const STRONG_CLOSE: string = '</strong>';
const BR_SPLIT: string = '<br/><br/>';

/**
 * HtmlCompat.fromHtml(permissions_denied_message) — split paragraphs and bold permission name.
 */
export class WPPermissionDeniedMessageFormatter {
  static format(
    manager: resourceManager.ResourceManager,
    permissionLabel: ResourceStr
  ): WPPermissionDeniedMessageParts {
    const parts = new WPPermissionDeniedMessageParts();
    const permissionName = typeof permissionLabel === 'string'
      ? permissionLabel
      : manager.getStringSync((permissionLabel as Resource).id);
    const raw = manager.getStringSync($r('app.string.permissions_denied_message').id, permissionName);
    const segments = raw.split(BR_SPLIT);
    parts.lead = segments.length > 0 ? WPPermissionDeniedMessageFormatter.stripBreaks(segments[0]) : '';
    const tail = segments.length > 1 ? WPPermissionDeniedMessageFormatter.stripBreaks(segments[1]) : raw;
    const start = tail.indexOf(STRONG_OPEN);
    const end = tail.lastIndexOf(STRONG_CLOSE);
    if (start < 0 || end < start) {
      parts.beforeBold = tail;
      parts.bold = '';
      parts.afterBold = '';
      return parts;
    }
    parts.beforeBold = tail.substring(0, start);
    parts.bold = tail.substring(start + STRONG_OPEN.length, end);
    parts.afterBold = tail.substring(end + STRONG_CLOSE.length);
    return parts;
  }

  private static stripBreaks(text: string): string {
    return text.replace(/<br\/?>/g, '');
  }
}