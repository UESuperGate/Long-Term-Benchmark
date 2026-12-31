import { wpComV11RestClient } from '../../connectivity/WpComV11RestClient';
import { wpComRestClient } from '../../connectivity/WpComRestClient';
import { SiteRecord } from '../../persistence/model/SiteRecord';
import { appPreferencesStore } from '../../persistence/AppPreferencesStore';
import { SiteSettingsRecord } from '../model/SiteSettingsRecord';

const settingsKey = (localId: number): string => `site_settings_${localId}`;

export class SiteSettingsRepository {
  async loadCached(localSiteId: number): Promise<SiteSettingsRecord | undefined> {
    const raw = await appPreferencesStore.getString(settingsKey(localSiteId), '');
    if (raw.length === 0) {
      return undefined;
    }
    try {
      const parsed = JSON.parse(raw) as SiteSettingsRecord;
      parsed.localSiteId = localSiteId;
      return parsed;
    } catch (_e) {
      return undefined;
    }
  }

  async saveCached(settings: SiteSettingsRecord): Promise<void> {
    await appPreferencesStore.setString(settingsKey(settings.localSiteId), JSON.stringify(settings));
  }

  seedFromSite(site: SiteRecord, cached?: SiteSettingsRecord): SiteSettingsRecord {
    const out = cached ?? new SiteSettingsRecord();
    out.localSiteId = site.localId;
    if (out.title.length === 0) {
      out.title = site.name;
    }
    if (out.address.length === 0) {
      out.address = site.url;
    }
    if (!site.isWpCom && !site.isUsingWpComRestApi) {
      out.apiRestUsername = site.apiRestUsername;
      out.apiRestPassword = site.apiRestPassword;
    }
    return out;
  }

  async fetchRemoteWpComSettings(site: SiteRecord): Promise<SiteSettingsRecord> {
    const response = await wpComV11RestClient.getV11(`sites/${site.siteId}/settings`);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw new Error(`settings fetch failed: ${response.statusCode}`);
    }
    const body = JSON.parse(response.body) as Record<string, Object>;
    const settings = await this.loadCached(site.localId) ?? new SiteSettingsRecord();
    settings.localSiteId = site.localId;
    settings.title = String(body['name'] ?? body['blogname'] ?? settings.title);
    settings.tagline = String(body['description'] ?? body['blogdescription'] ?? settings.tagline);
    settings.address = String(body['URL'] ?? body['siteurl'] ?? settings.address);
    if (body['blog_public'] !== undefined) {
      settings.blogPublic = Number(body['blog_public']);
    }
    settings.language = String(body['lang_id'] ?? body['language'] ?? settings.language);
    settings.timezone = String(body['timezone'] ?? settings.timezone);
    settings.dateFormat = String(body['date_format'] ?? settings.dateFormat);
    settings.timeFormat = String(body['time_format'] ?? settings.timeFormat);
    settings.defaultCategory = Number(body['default_category'] ?? settings.defaultCategory);
    settings.defaultPostFormat = String(body['default_post_format'] ?? settings.defaultPostFormat);
    settings.postsPerPage = Number(body['posts_per_page'] ?? settings.postsPerPage);
    settings.weekStartsOn = Number(body['start_of_week'] ?? settings.weekStartsOn);
    if (body['default_comment_status'] !== undefined) {
      settings.allowComments = String(body['default_comment_status']) === 'open';
    }
    await this.saveCached(settings);
    return settings;
  }

  async postWpComSettings(site: SiteRecord, patch: Record<string, string | number | boolean>): Promise<void> {
    const keys = Object.keys(patch);
    if (keys.length === 0) {
      return;
    }
    const response = await wpComRestClient.postV11(`sites/${site.siteId}/settings`, patch);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw new Error(`settings post failed: ${response.statusCode}`);
    }
    const cached = await this.loadCached(site.localId) ?? new SiteSettingsRecord();
    cached.localSiteId = site.localId;
    if (patch['blogname'] !== undefined) {
      cached.title = String(patch['blogname']);
    }
    if (patch['blogdescription'] !== undefined) {
      cached.tagline = String(patch['blogdescription']);
    }
    await this.saveCached(cached);
  }

  async fetchActivePurchases(site: SiteRecord): Promise<boolean> {
    const response = await wpComRestClient.getV1(`sites/${site.siteId}/purchases`);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw new Error('purchases_request_error');
    }
    const body = JSON.parse(response.body) as Record<string, Object>;
    const list = body['originalResponse'] as Array<Record<string, Object>> | undefined;
    if (!list) {
      return false;
    }
    for (const item of list) {
      if (Number(item['active'] ?? 0) === 1) {
        return true;
      }
    }
    return false;
  }
}

export const siteSettingsRepository: SiteSettingsRepository = new SiteSettingsRepository();