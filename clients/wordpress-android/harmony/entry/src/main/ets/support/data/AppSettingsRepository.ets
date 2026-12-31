import { wpComRestClient } from '../../connectivity/WpComRestClient';
import { appPreferencesStore } from '../../persistence/AppPreferencesStore';
import { AccountSessionStore } from '../../persistence/AccountSessionStore';
import { WpNetworkMonitor } from '../../connectivity/WpNetworkMonitor';

export const KEY_SEND_USAGE_STATS: string = 'wp_pref_send_usage_stats';
export const KEY_SEND_CRASH: string = 'pref_key_send_crash';
export const KEY_APP_THEME: string = 'pref_key_app_theme';
export const KEY_IMAGE_OPTIMIZE: string = 'IMAGE_OPTIMIZE_ENABLED';
export const KEY_IMAGE_WIDTH: string = 'IMAGE_OPTIMIZE_WIDTH';
export const KEY_IMAGE_QUALITY: string = 'IMAGE_OPTIMIZE_QUALITY';
export const KEY_VIDEO_OPTIMIZE: string = 'VIDEO_OPTIMIZE_ENABLED';
export const KEY_VIDEO_WIDTH: string = 'VIDEO_OPTIMIZE_WIDTH';
export const KEY_VIDEO_QUALITY: string = 'VIDEO_OPTIMIZE_QUALITY';
export const KEY_STRIP_LOCATION: string = 'STRIP_IMAGE_LOCATION';
export const KEY_OPEN_JETPACK_LINKS: string = 'OPEN_WEB_LINKS_WITH_JETPACK';
export const KEY_ANNOUNCEMENT_VERSION: string = 'feature_announcement_app_version_name';
const DEFAULT_IMAGE_QUALITY: number = 85;
const DEFAULT_IMAGE_WIDTH: number = 2048;
const DEFAULT_VIDEO_QUALITY: number = 85;
const DEFAULT_VIDEO_WIDTH: number = 1920;

export interface AnnouncementSummary {
  versionName: string;
  detailsUrl: string;
}

export interface LocalMediaPrefs {
  imageOptimize: boolean;
  imageWidth: number;
  imageQuality: number;
  videoOptimize: boolean;
  videoWidth: number;
  videoQuality: number;
  stripLocation: boolean;
  openJetpackLinks: boolean;
  sendUsage: boolean;
  sendCrash: boolean;
  themeIndex: number;
}

interface TracksOptOutBody {
  tracks_opt_out: boolean;
}

export class AppSettingsRepository {
  async loadLocalMediaPrefs(): Promise<LocalMediaPrefs> {
    const prefs: LocalMediaPrefs = {
      imageOptimize: await appPreferencesStore.getBoolean(KEY_IMAGE_OPTIMIZE, true),
      imageWidth: await appPreferencesStore.getNumber(KEY_IMAGE_WIDTH, DEFAULT_IMAGE_WIDTH),
      imageQuality: await appPreferencesStore.getNumber(KEY_IMAGE_QUALITY, DEFAULT_IMAGE_QUALITY),
      videoOptimize: await appPreferencesStore.getBoolean(KEY_VIDEO_OPTIMIZE, false),
      videoWidth: await appPreferencesStore.getNumber(KEY_VIDEO_WIDTH, DEFAULT_VIDEO_WIDTH),
      videoQuality: await appPreferencesStore.getNumber(KEY_VIDEO_QUALITY, DEFAULT_VIDEO_QUALITY),
      stripLocation: await appPreferencesStore.getBoolean(KEY_STRIP_LOCATION, false),
      openJetpackLinks: await appPreferencesStore.getBoolean(KEY_OPEN_JETPACK_LINKS, false),
      sendUsage: await appPreferencesStore.getBoolean(KEY_SEND_USAGE_STATS, true),
      sendCrash: await appPreferencesStore.getBoolean(KEY_SEND_CRASH, true),
      themeIndex: await appPreferencesStore.getNumber(KEY_APP_THEME, 0)
    };
    return prefs;
  }

  async saveBoolean(key: string, value: boolean): Promise<void> {
    await appPreferencesStore.setBoolean(key, value);
  }

  async saveNumber(key: string, value: number): Promise<void> {
    await appPreferencesStore.setNumber(key, value);
  }

  async syncAccountUsageOptOut(): Promise<'ok' | 'auth' | 'error' | 'skipped'> {
    if (!AccountSessionStore.isSignedIn()) {
      return 'skipped';
    }
    const online = await WpNetworkMonitor.isNetworkAvailable();
    if (!online) {
      return 'error';
    }
    const response = await wpComRestClient.getV11('me/settings/');
    if (response.code === 401 || response.code === 403) {
      return 'auth';
    }
    if (response.code < 200 || response.code >= 300) {
      return 'error';
    }
    try {
      const json = JSON.parse(response.body) as Record<string, Object>;
      const tracksOptOut = json['tracks_opt_out'] === true;
      await appPreferencesStore.setBoolean(KEY_SEND_USAGE_STATS, !tracksOptOut);
      return 'ok';
    } catch (_e) {
      return 'error';
    }
  }

  async postUsageStats(enabled: boolean): Promise<'ok' | 'auth' | 'error' | 'skipped'> {
    await appPreferencesStore.setBoolean(KEY_SEND_USAGE_STATS, enabled);
    if (!AccountSessionStore.isSignedIn()) {
      return 'skipped';
    }
    const online = await WpNetworkMonitor.isNetworkAvailable();
    if (!online) {
      return 'error';
    }
    const tracksOptOut = !enabled;
    const postBody: TracksOptOutBody = { tracks_opt_out: tracksOptOut };
    const response = await wpComRestClient.postV11('me/settings/', JSON.stringify(postBody),
      undefined, { 'Content-Type': 'application/json' });
    if (response.code === 401 || response.code === 403) {
      return 'auth';
    }
    if (response.code < 200 || response.code >= 300) {
      return 'error';
    }
    return 'ok';
  }

  async fetchFeatureAnnouncement(appId: string, appVersion: string): Promise<AnnouncementSummary | undefined> {
    const cached = await appPreferencesStore.getString(KEY_ANNOUNCEMENT_VERSION, '');
    const online = await WpNetworkMonitor.isNetworkAvailable();
    if (!online) {
      const summary: AnnouncementSummary = { versionName: cached, detailsUrl: '' };
      return cached.length > 0 ? summary : undefined;
    }
    const announcementQuery = {} as Record<string, string>;
    announcementQuery.app_id = appId;
    announcementQuery.app_version = appVersion;
    const response = await wpComRestClient.getV2('mobile/feature-announcements/', announcementQuery);
    if (response.code < 200 || response.code >= 300) {
      const summary: AnnouncementSummary = { versionName: cached, detailsUrl: '' };
      return cached.length > 0 ? summary : undefined;
    }
    try {
      const json = JSON.parse(response.body) as Record<string, Object>;
      const list = json['announcements'] as Array<Record<string, Object>> | undefined;
      if (list === undefined || list.length === 0) {
        return undefined;
      }
      const first = list[0];
      const versionName = String(first['appVersionName'] ?? first['app_version_name'] ?? '');
      const detailsUrl = String(first['details_url'] ?? first['detailsUrl'] ?? '');
      if (versionName.length > 0) {
        await appPreferencesStore.setString(KEY_ANNOUNCEMENT_VERSION, versionName);
      }
      return { versionName, detailsUrl };
    } catch (_e) {
      return undefined;
    }
  }
}

export const appSettingsRepository: AppSettingsRepository = new AppSettingsRepository();