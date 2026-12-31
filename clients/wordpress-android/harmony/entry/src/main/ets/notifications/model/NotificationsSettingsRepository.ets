import { wpComRestClient } from '../../connectivity/WpComRestClient';
import { appPreferencesStore } from '../../persistence/AppPreferencesStore';
import { AccountSessionStore } from '../../persistence/AccountSessionStore';
import { SiteItem } from './NotificationsSettingsPage2/SiteItem';

const KEY_MASTER: string = 'wp_pref_notifications_master';
const KEY_PENDING_DRAFTS: string = 'wp_pref_notification_pending_drafts';
const KEY_SETTINGS_CACHE: string = 'wp_notifications_settings_cache_json';

interface WpComMuteSettings {
  mute: boolean;
}

interface WpComNotifyPatch {
  wpcom: WpComMuteSettings;
}

interface OtherDraftsSettings {
  pending_drafts: boolean;
}

interface OtherNotifyPatch {
  other: OtherDraftsSettings;
}

export interface NotificationsSitesLoad {
  own: SiteItem[];
  followed: SiteItem[];
}

export class NotificationsSettingsRepository {
  async loadMasterEnabled(): Promise<boolean> {
    return await appPreferencesStore.getBoolean(KEY_MASTER, true);
  }

  async saveMasterEnabled(enabled: boolean): Promise<void> {
    await appPreferencesStore.setBoolean(KEY_MASTER, enabled);
    const wpcom: WpComMuteSettings = { mute: !enabled };
    const patch: WpComNotifyPatch = { wpcom };
    await this.postSettingsPatch(patch);
  }

  async loadPendingDraftsEnabled(): Promise<boolean> {
    return await appPreferencesStore.getBoolean(KEY_PENDING_DRAFTS, true);
  }

  async savePendingDraftsEnabled(enabled: boolean): Promise<void> {
    await appPreferencesStore.setBoolean(KEY_PENDING_DRAFTS, enabled);
    const other: OtherDraftsSettings = { pending_drafts: enabled };
    const patch: OtherNotifyPatch = { other };
    await this.postSettingsPatch(patch);
  }

  async refreshRemoteSettings(): Promise<void> {
    if (!AccountSessionStore.isSignedIn()) {
      return;
    }
    const response = await wpComRestClient.getV11('me/notifications/settings/');
    await appPreferencesStore.setString(KEY_SETTINGS_CACHE, response.body);
  }

  async loadSitesFromCache(): Promise<NotificationsSitesLoad> {
    const json = await appPreferencesStore.getString(KEY_SETTINGS_CACHE, '');
    const empty: NotificationsSitesLoad = { own: [], followed: [] };
    if (json.length === 0) {
      return empty;
    }
    try {
      const payload = JSON.parse(json) as Record<string, Object>;
      const blogs = payload['blogs'] as Array<Record<string, Object>> | undefined;
      const own: SiteItem[] = [];
      const followed: SiteItem[] = [];
      if (blogs !== undefined) {
        for (let i = 0; i < blogs.length; i++) {
          const blog = blogs[i];
          const item: SiteItem = {
            id: String(blog['blog_id'] ?? blog['ID'] ?? i),
            name: String(blog['name'] ?? blog['blog_name'] ?? ''),
            notifyPosts: blog['new_post'] === true,
            emailPosts: blog['email_new_post'] === true,
            emailComments: blog['email_new_comment'] === true,
            frequency: String(blog['email_new_post_frequency'] ?? 'instantly')
          };
          if (blog['is_following'] === true) {
            followed.push(item);
          } else {
            own.push(item);
          }
        }
      }
      const result: NotificationsSitesLoad = { own, followed };
      return result;
    } catch (_error) {
      return empty;
    }
  }

  private async postSettingsPatch(section: WpComNotifyPatch | OtherNotifyPatch): Promise<void> {
    if (!AccountSessionStore.isSignedIn()) {
      return;
    }
    try {
      const headers: Record<string, string> = {} as Record<string, string>;
      headers['Content-Type'] = 'application/json';
      await wpComRestClient.postV11('me/notifications/settings', JSON.stringify(section), undefined, headers);
    } catch (_error) {
      console.error('NotificationsSettingsRepository.postSettingsPatch failed');
    }
  }
}

export const notificationsSettingsRepository: NotificationsSettingsRepository =
  new NotificationsSettingsRepository();