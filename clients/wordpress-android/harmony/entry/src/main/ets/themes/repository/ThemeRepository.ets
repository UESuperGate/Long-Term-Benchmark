import { relationalStore } from '@kit.ArkData';
import { wpComRestClient } from '../../connectivity/WpComRestClient';
import { WpHttpTransport } from '../../connectivity/WpHttpTransport';
import { WpComAuthProvider } from '../../connectivity/WpComAuthProvider';
import { WpHttpMethod, WpHttpRequestOptions } from '../../connectivity/model/WpNetworkTypes';
import { WPCOM_PUBLIC_API_V1_2_BASE, WPCOM_PUBLIC_API_V1_BASE } from '../../connectivity/WpNetworkConstants';
import { wordPressRdbStore } from '../../persistence/WordPressRdbStore';
import { appPreferencesStore } from '../../persistence/AppPreferencesStore';
import { JetpackSiteSnapshot } from '../../sites/repository/SiteRepository';
import { ThemeRecord } from '../model/ThemeRecord';
import { normalizeScreenshotUrl } from '../util/ThemeWebUrlBuilder';

const THEME_TYPE_EXTERNAL: string = 'managed-external';
const WPCOM_MOBILE_FRIENDLY_SLUG: string = 'mobile-friendly';
const PREF_LAST_WPCOM_THEME_SYNC: string = 'last_wpcom_theme_sync';
const PREF_THEME_IMAGE_WIDTH: string = 'theme_image_size_width';
const DEFAULT_THEME_IMAGE_WIDTH: number = 400;
const WP_COM_THEMES_SYNC_MS: number = 1000 * 60 * 60 * 24 * 3;
const WPCOM_THEME_CATALOG_SITE_ID: number = -1;

export interface ThemeSyncResult {
  ok: boolean;
  error?: string;
}

export interface ThemeCurrentResult {
  ok: boolean;
  theme?: ThemeRecord;
  error?: string;
}

export interface ThemeInstallResult {
  ok: boolean;
  theme?: ThemeRecord;
  error?: string;
}

interface ThemeActivateBody {
  theme: string;
}

interface EmptyPostBody {
}

interface WpComThemesNumberQuery {
  number: string;
}

let wpComCatalogCache: ThemeRecord[] = [];
let fetchingInstalled: Set<number> = new Set();

function themeRow(record: ThemeRecord): relationalStore.ValuesBucket {
  const row: relationalStore.ValuesBucket = {
    'LOCAL_SITE_ID': record.localSiteId,
    'THEME_ID': record.themeId,
    'NAME': record.name,
    'DESCRIPTION': record.description,
    'SLUG': record.slug,
    'VERSION': record.version,
    'AUTHOR_NAME': record.authorName,
    'AUTHOR_URL': record.authorUrl,
    'THEME_URL': record.themeUrl,
    'SCREENSHOT_URL': record.screenshotUrl,
    'DEMO_URL': record.demoUrl,
    'DOWNLOAD_URL': record.downloadUrl,
    'STYLESHEET': record.stylesheet,
    'CURRENCY': record.currency,
    'PRICE_TEXT': record.priceText,
    'FREE': record.free ? 1 : 0,
    'ACTIVE': record.active ? 1 : 0,
    'AUTO_UPDATE': record.autoUpdate ? 1 : 0,
    'AUTO_UPDATE_TRANSLATION': record.autoUpdateTranslation ? 1 : 0,
    'IS_WP_COM_THEME': record.wpComTheme ? 1 : 0,
    'EXTERNAL_THEME': record.externalTheme ? 1 : 0,
    'MOBILE_FRIENDLY_CATEGORY': record.mobileFriendlyCategory
  };
  return row;
}

function readThemeRow(rs: relationalStore.ResultSet): ThemeRecord {
  const theme: ThemeRecord = {
    localId: rs.getLong(rs.getColumnIndex('_id')),
    localSiteId: rs.getLong(rs.getColumnIndex('LOCAL_SITE_ID')),
    themeId: rs.getString(rs.getColumnIndex('THEME_ID')),
    name: rs.getString(rs.getColumnIndex('NAME')),
    description: rs.getString(rs.getColumnIndex('DESCRIPTION')),
    slug: rs.getString(rs.getColumnIndex('SLUG')),
    version: rs.getString(rs.getColumnIndex('VERSION')),
    authorName: rs.getString(rs.getColumnIndex('AUTHOR_NAME')),
    authorUrl: rs.getString(rs.getColumnIndex('AUTHOR_URL')),
    themeUrl: rs.getString(rs.getColumnIndex('THEME_URL')),
    screenshotUrl: rs.getString(rs.getColumnIndex('SCREENSHOT_URL')),
    demoUrl: rs.getString(rs.getColumnIndex('DEMO_URL')),
    downloadUrl: rs.getString(rs.getColumnIndex('DOWNLOAD_URL')),
    stylesheet: rs.getString(rs.getColumnIndex('STYLESHEET')),
    currency: rs.getString(rs.getColumnIndex('CURRENCY')),
    priceText: rs.getString(rs.getColumnIndex('PRICE_TEXT')),
    free: rs.getLong(rs.getColumnIndex('FREE')) === 1,
    active: rs.getLong(rs.getColumnIndex('ACTIVE')) === 1,
    autoUpdate: rs.getLong(rs.getColumnIndex('AUTO_UPDATE')) === 1,
    autoUpdateTranslation: rs.getLong(rs.getColumnIndex('AUTO_UPDATE_TRANSLATION')) === 1,
    wpComTheme: rs.getLong(rs.getColumnIndex('IS_WP_COM_THEME')) === 1,
    externalTheme: rs.getLong(rs.getColumnIndex('EXTERNAL_THEME')) === 1,
    mobileFriendlyCategory: rs.getString(rs.getColumnIndex('MOBILE_FRIENDLY_CATEGORY'))
  };
  return theme;
}

function mobileFriendlyCategory(taxonomies: Record<string, Object> | undefined): string {
  if (!taxonomies) {
    return '';
  }
  const mobile = taxonomies['theme_mobile_friendly'] as Array<Record<string, Object>> | undefined;
  if (!mobile) {
    return '';
  }
  for (const item of mobile) {
    const slug = String(item['slug'] ?? '');
    if (slug === WPCOM_MOBILE_FRIENDLY_SLUG) {
      continue;
    }
    return slug;
  }
  return '';
}

function mapWpComTheme(item: Record<string, Object>, localSiteId: number): ThemeRecord {
  const tier = item['theme_tier'] as Record<string, Object> | undefined;
  const tierSlug = tier ? String(tier['slug'] ?? '') : '';
  const free = tierSlug.length === 0 || tierSlug.toLowerCase() === 'free';
  const priceText = free ? '' : String(item['price'] ?? '');
  const themeType = String(item['theme_type'] ?? '');
  const theme: ThemeRecord = {
    localId: 0,
    localSiteId,
    themeId: String(item['id'] ?? ''),
    name: String(item['name'] ?? ''),
    description: String(item['description'] ?? ''),
    slug: String(item['slug'] ?? ''),
    version: String(item['version'] ?? ''),
    authorName: String(item['author'] ?? ''),
    authorUrl: String(item['author_uri'] ?? ''),
    themeUrl: String(item['theme_uri'] ?? ''),
    screenshotUrl: String(item['screenshot'] ?? ''),
    demoUrl: String(item['demo_uri'] ?? ''),
    downloadUrl: String(item['download_uri'] ?? ''),
    stylesheet: String(item['stylesheet'] ?? ''),
    currency: '',
    priceText,
    free,
    active: false,
    autoUpdate: false,
    autoUpdateTranslation: false,
    wpComTheme: true,
    externalTheme: themeType === THEME_TYPE_EXTERNAL,
    mobileFriendlyCategory: mobileFriendlyCategory(item['taxonomies'] as Record<string, Object> | undefined)
  };
  return theme;
}

function mapJetpackTheme(item: Record<string, Object>, localSiteId: number): ThemeRecord {
  const theme: ThemeRecord = {
    localId: 0,
    localSiteId,
    themeId: String(item['id'] ?? ''),
    name: String(item['name'] ?? ''),
    description: String(item['description'] ?? ''),
    slug: '',
    version: String(item['version'] ?? ''),
    authorName: String(item['author'] ?? ''),
    authorUrl: String(item['author_uri'] ?? ''),
    themeUrl: String(item['theme_uri'] ?? ''),
    screenshotUrl: normalizeScreenshotUrl(String(item['screenshot'] ?? '')),
    demoUrl: '',
    downloadUrl: '',
    stylesheet: '',
    currency: '',
    priceText: '',
    free: true,
    active: item['active'] === true,
    autoUpdate: item['autoupdate'] === true,
    autoUpdateTranslation: item['autoupdate_translation'] === true,
    wpComTheme: false,
    externalTheme: false,
    mobileFriendlyCategory: ''
  };
  return theme;
}

function themeSyncOk(): ThemeSyncResult {
  const result: ThemeSyncResult = { ok: true };
  return result;
}

function themeSyncFail(error: string): ThemeSyncResult {
  const result: ThemeSyncResult = { ok: false, error: error };
  return result;
}

export class ThemeRepository {
  static async getThemeImageWidth(): Promise<number> {
    const value = await appPreferencesStore.getNumber(PREF_THEME_IMAGE_WIDTH, DEFAULT_THEME_IMAGE_WIDTH);
    return value > 0 ? value : DEFAULT_THEME_IMAGE_WIDTH;
  }

  static async setThemeImageWidthIfLarger(width: number): Promise<void> {
    const current = await ThemeRepository.getThemeImageWidth();
    if (width > current) {
      await appPreferencesStore.setNumber(PREF_THEME_IMAGE_WIDTH, width);
    }
  }

  static async getLastWpComSyncMs(): Promise<number> {
    return await appPreferencesStore.getNumber(PREF_LAST_WPCOM_THEME_SYNC, 0);
  }

  static async touchLastWpComSync(): Promise<void> {
    await appPreferencesStore.setNumber(PREF_LAST_WPCOM_THEME_SYNC, Date.now());
  }

  static shouldSyncWpComThemes(force: boolean): Promise<boolean> {
    return ThemeRepository.getLastWpComSyncMs().then((last) => {
      if (force) {
        return true;
      }
      return Date.now() - last > WP_COM_THEMES_SYNC_MS;
    });
  }

  static async loadWpComCatalogFromDb(): Promise<ThemeRecord[]> {
    const store = await wordPressRdbStore.openStore();
    const predicates = new relationalStore.RdbPredicates('ThemeModel');
    predicates.equalTo('LOCAL_SITE_ID', WPCOM_THEME_CATALOG_SITE_ID).equalTo('IS_WP_COM_THEME', 1);
    const rs = await store.query(predicates);
    const items: ThemeRecord[] = [];
    try {
      while (rs.goToNextRow()) {
        items.push(readThemeRow(rs));
      }
    } finally {
      rs.close();
    }
    wpComCatalogCache = items;
    return items;
  }

  static async loadSiteThemesFromDb(localSiteId: number): Promise<ThemeRecord[]> {
    const store = await wordPressRdbStore.openStore();
    const predicates = new relationalStore.RdbPredicates('ThemeModel');
    predicates.equalTo('LOCAL_SITE_ID', localSiteId).equalTo('IS_WP_COM_THEME', 0);
    const rs = await store.query(predicates);
    const items: ThemeRecord[] = [];
    try {
      while (rs.goToNextRow()) {
        items.push(readThemeRow(rs));
      }
    } finally {
      rs.close();
    }
    return items;
  }

  private static async replaceCatalogThemes(themes: ThemeRecord[]): Promise<void> {
    const store = await wordPressRdbStore.openStore();
    const deletePred = new relationalStore.RdbPredicates('ThemeModel');
    deletePred.equalTo('LOCAL_SITE_ID', WPCOM_THEME_CATALOG_SITE_ID).equalTo('IS_WP_COM_THEME', 1);
    await store.delete(deletePred);
    for (const theme of themes) {
      theme.localSiteId = WPCOM_THEME_CATALOG_SITE_ID;
      theme.wpComTheme = true;
      await store.insert('ThemeModel', themeRow(theme));
    }
    wpComCatalogCache = themes;
  }

  private static async replaceSiteInstalledThemes(localSiteId: number, themes: ThemeRecord[]): Promise<void> {
    const store = await wordPressRdbStore.openStore();
    const deletePred = new relationalStore.RdbPredicates('ThemeModel');
    deletePred.equalTo('LOCAL_SITE_ID', localSiteId).equalTo('IS_WP_COM_THEME', 0);
    await store.delete(deletePred);
    for (const theme of themes) {
      theme.localSiteId = localSiteId;
      theme.wpComTheme = false;
      await store.insert('ThemeModel', themeRow(theme));
    }
  }

  static async setActiveTheme(localSiteId: number, themeId: string): Promise<void> {
    const store = await wordPressRdbStore.openStore();
    const clearPred = new relationalStore.RdbPredicates('ThemeModel');
    clearPred.equalTo('LOCAL_SITE_ID', localSiteId);
    const clearRow: relationalStore.ValuesBucket = { 'ACTIVE': 0 };
    await store.update(clearRow, clearPred);
    const activePred = new relationalStore.RdbPredicates('ThemeModel');
    activePred.equalTo('LOCAL_SITE_ID', localSiteId).equalTo('THEME_ID', themeId);
    const activeRow: relationalStore.ValuesBucket = { 'ACTIVE': 1 };
    await store.update(activeRow, activePred);
  }

  static getWpComThemes(): ThemeRecord[] {
    const copy: ThemeRecord[] = [];
    for (let i = 0; i < wpComCatalogCache.length; i++) {
      copy.push(wpComCatalogCache[i]);
    }
    return copy;
  }

  static async getInstalledThemeByIdAsync(localSiteId: number, themeId: string): Promise<ThemeRecord | undefined> {
    const store = await wordPressRdbStore.openStore();
    const predicates = new relationalStore.RdbPredicates('ThemeModel');
    predicates.equalTo('LOCAL_SITE_ID', localSiteId).equalTo('THEME_ID', themeId);
    const rs = await store.query(predicates);
    try {
      if (rs.goToFirstRow()) {
        return readThemeRow(rs);
      }
      return undefined;
    } finally {
      rs.close();
    }
  }

  static getWpComThemeById(themeId: string): ThemeRecord | undefined {
    const normalized = themeId.replace('-wpcom', '');
    return wpComCatalogCache.find((t) => t.themeId === normalized);
  }

  static async getActiveThemeForSite(localSiteId: number): Promise<ThemeRecord | undefined> {
    const store = await wordPressRdbStore.openStore();
    const predicates = new relationalStore.RdbPredicates('ThemeModel');
    predicates.equalTo('LOCAL_SITE_ID', localSiteId).equalTo('ACTIVE', 1);
    const rs = await store.query(predicates);
    try {
      if (rs.goToFirstRow()) {
        return readThemeRow(rs);
      }
      return undefined;
    } finally {
      rs.close();
    }
  }

  static async upsertSiteTheme(localSiteId: number, theme: ThemeRecord): Promise<void> {
    const store = await wordPressRdbStore.openStore();
    theme.localSiteId = localSiteId;
    const predicates = new relationalStore.RdbPredicates('ThemeModel');
    predicates.equalTo('LOCAL_SITE_ID', localSiteId).equalTo('THEME_ID', theme.themeId);
    const existing = await store.query(predicates, ['_id']);
    try {
      if (existing.goToFirstRow()) {
        await store.update(themeRow(theme), predicates);
      } else {
        await store.insert('ThemeModel', themeRow(theme));
      }
    } finally {
      existing.close();
    }
  }

  static async fetchWpComThemes(force: boolean): Promise<ThemeSyncResult> {
    const should = await ThemeRepository.shouldSyncWpComThemes(force);
    if (!should) {
      await ThemeRepository.loadWpComCatalogFromDb();
      return themeSyncOk();
    }
    const transport = WpHttpTransport.getShared();
    const url = `${WPCOM_PUBLIC_API_V1_2_BASE}themes/`;
    const themesQuery = {} as Record<string, string>;
    themesQuery.number = '500';
    const request: WpHttpRequestOptions = {
      method: WpHttpMethod.GET,
      url: url,
      query: themesQuery,
      auth: WpComAuthProvider.resolveAuth(),
      attachLocale: true
    };
    const response = await transport.execute(request);
    await ThemeRepository.touchLastWpComSync();
    if (response.statusCode < 200 || response.statusCode >= 300) {
      return themeSyncFail(response.body);
    }
    try {
      const json = JSON.parse(response.body) as Record<string, Object>;
      const raw = json['themes'] as Array<Record<string, Object>> | undefined;
      const themes: ThemeRecord[] = [];
      if (raw) {
        for (const item of raw) {
          themes.push(mapWpComTheme(item, WPCOM_THEME_CATALOG_SITE_ID));
        }
      }
      await ThemeRepository.replaceCatalogThemes(themes);
      return themeSyncOk();
    } catch (e) {
      return themeSyncFail(String(e));
    }
  }

  static isFetchingInstalled(localSiteId: number): boolean {
    return fetchingInstalled.has(localSiteId);
  }

  static async fetchInstalledThemes(site: JetpackSiteSnapshot): Promise<ThemeSyncResult> {
    if (!site.isJetpackConnected || !site.isUsingWpComRestApi) {
      return themeSyncOk();
    }
    if (fetchingInstalled.has(site.localId)) {
      return themeSyncOk();
    }
    fetchingInstalled.add(site.localId);
    const transport = WpHttpTransport.getShared();
    const url = `${WPCOM_PUBLIC_API_V1_BASE}sites/${site.siteId}/themes/`;
    const installedRequest: WpHttpRequestOptions = {
      method: WpHttpMethod.GET,
      url: url,
      auth: WpComAuthProvider.resolveAuth(),
      attachLocale: true
    };
    const response = await transport.execute(installedRequest);
    fetchingInstalled.delete(site.localId);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      return themeSyncFail(response.body);
    }
    try {
      const json = JSON.parse(response.body) as Record<string, Object>;
      const raw = json['themes'] as Array<Record<string, Object>> | undefined;
      const themes: ThemeRecord[] = [];
      if (raw) {
        for (const item of raw) {
          themes.push(mapJetpackTheme(item, site.localId));
        }
      }
      await ThemeRepository.replaceSiteInstalledThemes(site.localId, themes);
      return themeSyncOk();
    } catch (e) {
      return themeSyncFail(String(e));
    }
  }

  static async fetchCurrentTheme(site: JetpackSiteSnapshot): Promise<ThemeCurrentResult> {
    if (site.siteId <= 0) {
      const missing: ThemeCurrentResult = { ok: false, error: 'missing site id' };
      return missing;
    }
    const response = await wpComRestClient.getV11(`sites/${site.siteId}/themes/mine/`);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      const failed: ThemeCurrentResult = { ok: false, error: response.body };
      return failed;
    }
    try {
      const item = JSON.parse(response.body) as Record<string, Object>;
      const theme = mapWpComTheme(item, site.localId);
      theme.active = true;
      theme.wpComTheme = item['theme_type'] !== undefined;
      await ThemeRepository.setActiveTheme(site.localId, theme.themeId);
      await ThemeRepository.upsertSiteTheme(site.localId, theme);
      const success: ThemeCurrentResult = { ok: true, theme: theme };
      return success;
    } catch (e) {
      const err: ThemeCurrentResult = { ok: false, error: String(e) };
      return err;
    }
  }

  private static installThemeId(theme: ThemeRecord): string {
    if (theme.themeId.endsWith('-wpcom')) {
      return theme.themeId;
    }
    return `${theme.themeId}-wpcom`;
  }

  static async installTheme(site: JetpackSiteSnapshot, theme: ThemeRecord): Promise<ThemeInstallResult> {
    const themeId = ThemeRepository.installThemeId(theme);
    const emptyBody: EmptyPostBody = {};
    const response = await wpComRestClient.postV11(`sites/${site.siteId}/themes/${themeId}/install`, emptyBody);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      const failed: ThemeInstallResult = { ok: false, error: response.body };
      return failed;
    }
    try {
      const item = JSON.parse(response.body) as Record<string, Object>;
      const installed = mapJetpackTheme(item, site.localId);
      await ThemeRepository.upsertSiteTheme(site.localId, installed);
      const success: ThemeInstallResult = { ok: true, theme: installed };
      return success;
    } catch (e) {
      const err: ThemeInstallResult = { ok: false, error: String(e) };
      return err;
    }
  }

  static async activateTheme(site: JetpackSiteSnapshot, theme: ThemeRecord): Promise<ThemeSyncResult> {
    const activateBody: ThemeActivateBody = { theme: theme.themeId };
    const response = await wpComRestClient.postV11(`sites/${site.siteId}/themes/mine/`, activateBody);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      return themeSyncFail(response.body);
    }
    try {
      const item = JSON.parse(response.body) as Record<string, Object>;
      const activeId = String(item['id'] ?? theme.themeId);
      await ThemeRepository.setActiveTheme(site.localId, activeId);
      theme.active = true;
      theme.themeId = activeId;
      await ThemeRepository.upsertSiteTheme(site.localId, theme);
      return themeSyncOk();
    } catch (e) {
      return themeSyncFail(String(e));
    }
  }

  static async findThemeForSite(site: JetpackSiteSnapshot, themeId: string): Promise<ThemeRecord | undefined> {
    const installed = await ThemeRepository.getInstalledThemeByIdAsync(site.localId, themeId);
    if (installed) {
      return installed;
    }
    const wp = ThemeRepository.getWpComThemeById(themeId);
    if (wp) {
      return wp;
    }
    return await ThemeRepository.getInstalledThemeByIdAsync(site.localId, `${themeId}-wpcom`);
  }
}