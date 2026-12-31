import { WpHttpTransport } from '../../connectivity/WpHttpTransport';
import { WpHttpMethod, WpHttpRequestOptions, WpHttpResponse } from '../../connectivity/model/WpNetworkTypes';
import { wpComRestClient } from '../../connectivity/WpComRestClient';
import { encodeWpComPluginName, wpComV12RestClient } from '../../connectivity/WpComV12RestClient';
import { wpSiteDirectRestClient } from '../../connectivity/WpSiteDirectRestClient';
import { WpApiClientKind, WpApiRootResolver } from '../../connectivity/WpApiRootResolver';
import { SiteRecord } from '../../persistence/model/SiteRecord';
import { PluginDirectoryType, PluginListItemModel, SitePluginRecord, WpOrgPluginRecord } from '../model/PluginRecords';

const WPORG_INFO_11: string = 'https://api.wordpress.org:443/plugins/info/1.1/';
const WPORG_PAGE_SIZE: number = 50;

export interface PluginDirectoryFetchResult {
  items: PluginListItemModel[];
  page: number;
  pages: number;
  error?: string;
}

export interface SitePluginsFetchResult {
  plugins: SitePluginRecord[];
  error?: string;
}

export interface WpOrgPluginFetchResult {
  plugin?: WpOrgPluginRecord;
  error?: string;
}

export interface SitePluginMutationResult {
  plugin?: SitePluginRecord;
  error?: string;
}

export interface SitePluginDeleteResult {
  ok: boolean;
  error?: string;
}

interface WpOrgFieldsQuery {
  fields: string;
}

interface PluginConfigureBody {
  active: boolean;
  autoupdate: boolean;
}

interface PluginStatusBody {
  status: string;
}

interface PluginSlugBody {
  slug: string;
}

function httpOk(response: WpHttpResponse): boolean {
  return response.statusCode >= 200 && response.statusCode < 300;
}

function parseJsonBody(response: WpHttpResponse): Object | undefined {
  if (response.body === undefined || response.body.length === 0) {
    return undefined;
  }
  try {
    return JSON.parse(response.body) as Object;
  } catch (_e) {
    return undefined;
  }
}

function pickIcon(icons: Object | undefined): string {
  if (icons === undefined) {
    return '';
  }
  const rec = icons as Record<string, Object>;
  const keys = Object.keys(rec);
  for (let i = keys.length - 1; i >= 0; i--) {
    const val = rec[keys[i]];
    if (typeof val === 'string' && val.length > 0) {
      return val;
    }
  }
  return '';
}

function wpOrgItemFromResponse(row: Object): PluginListItemModel {
  const obj = row as Record<string, Object>;
  const item = new PluginListItemModel();
  item.slug = String(obj['slug'] ?? '');
  item.name = String(obj['name'] ?? '');
  item.displayName = item.name;
  item.authorName = String(obj['author'] ?? obj['author_name'] ?? '');
  item.iconUrl = pickIcon(obj['icons'] as Object);
  item.wpOrgVersion = String(obj['version'] ?? '');
  const rating = obj['rating'];
  item.rating = typeof rating === 'number' ? rating : Number(rating ?? 0);
  return item;
}

function sitePluginFromWpCom(site: SiteRecord, row: Object): SitePluginRecord {
  const obj = row as Record<string, Object>;
  const record = new SitePluginRecord();
  record.localSiteId = site.localId;
  record.name = String(obj['name'] ?? obj['id'] ?? '');
  record.displayName = String(obj['display_name'] ?? obj['name'] ?? record.name);
  record.slug = String(obj['slug'] ?? '');
  record.version = String(obj['version'] ?? '');
  record.description = String(obj['description'] ?? '');
  record.authorName = String(obj['author'] ?? '');
  record.authorUrl = String(obj['author_uri'] ?? '');
  record.pluginUrl = String(obj['plugin_uri'] ?? '');
  record.isActive = Boolean(obj['active']);
  record.isAutoUpdateEnabled = Boolean(obj['autoupdate']);
  return record;
}

function sitePluginFromWpApi(site: SiteRecord, row: Object): SitePluginRecord {
  const obj = row as Record<string, Object>;
  const record = new SitePluginRecord();
  record.localSiteId = site.localId;
  record.name = String(obj['plugin'] ?? obj['id'] ?? '');
  record.displayName = String(obj['name'] ?? record.name);
  record.slug = String(obj['slug'] ?? '');
  record.version = String(obj['version'] ?? '');
  record.description = String(obj['description'] ?? '');
  record.authorName = String(obj['author'] ?? '');
  record.pluginUrl = String(obj['plugin_uri'] ?? '');
  const status = String(obj['status'] ?? '');
  record.isActive = status === 'active';
  return record;
}

function wpOrgDirectoryParams(page: number, browse: string): Record<string, string> {
  return {
    'action': 'query_plugins',
    'request[page]': String(page),
    'request[per_page]': String(WPORG_PAGE_SIZE),
    'request[fields][banners]': '1',
    'request[fields][compatibility]': '1',
    'request[fields][icons]': '1',
    'request[fields][requires]': '1',
    'request[fields][sections]': '0',
    'request[fields][tested]': '0',
    'request[browse]': browse
  };
}

export class WpPluginNetworkClient {
  private readonly transport: WpHttpTransport;

  constructor(transport?: WpHttpTransport) {
    this.transport = transport ?? WpHttpTransport.getShared();
  }

  async fetchWpOrgDirectory(directoryType: PluginDirectoryType, page: number): Promise<PluginDirectoryFetchResult> {
    if (directoryType === PluginDirectoryType.FEATURED) {
      return await this.fetchFeatured(page);
    }
    let browse = 'popular';
    if (directoryType === PluginDirectoryType.NEW) {
      browse = 'new';
    } else if (directoryType === PluginDirectoryType.POPULAR) {
      browse = 'popular';
    }
    const query = wpOrgDirectoryParams(page, browse);
    const response = await this.transport.execute({
      method: WpHttpMethod.GET,
      url: WPORG_INFO_11,
      query,
      maxRetries: 3
    });
    const parsed = parseJsonBody(response);
    if (parsed === undefined) {
      return { items: [], page: 1, pages: 1, error: 'empty_response' };
    }
    const root = parsed as Record<string, Object>;
    const info = root['info'] as Record<string, Object> | undefined;
    const pageNum = Number(info?.['page'] ?? page);
    const pages = Number(info?.['pages'] ?? pageNum);
    const plugins = root['plugins'] as Object[] | undefined;
    const items: PluginListItemModel[] = [];
    if (plugins !== undefined) {
      for (let i = 0; i < plugins.length; i++) {
        items.push(wpOrgItemFromResponse(plugins[i]));
      }
    }
    return { items, page: pageNum, pages, error: httpOk(response) ? undefined : 'network_error' };
  }

  async searchWpOrg(search: string, page: number): Promise<PluginDirectoryFetchResult> {
    const query: Record<string, string> = {
      'action': 'query_plugins',
      'request[page]': String(page),
      'request[per_page]': String(WPORG_PAGE_SIZE),
      'request[fields][banners]': '1',
      'request[fields][compatibility]': '1',
      'request[fields][icons]': '1',
      'request[fields][requires]': '1',
      'request[fields][sections]': '0',
      'request[fields][tested]': '0',
      'request[search]': search
    };
    const response = await this.transport.execute({
      method: WpHttpMethod.GET,
      url: WPORG_INFO_11,
      query,
      maxRetries: 3
    });
    const parsed = parseJsonBody(response);
    if (parsed === undefined) {
      return { items: [], page: 1, pages: 1, error: 'empty_response' };
    }
    const root = parsed as Record<string, Object>;
    const info = root['info'] as Record<string, Object> | undefined;
    const pageNum = Number(info?.['page'] ?? 1);
    const pages = Number(info?.['pages'] ?? 1);
    const plugins = root['plugins'] as Object[] | undefined;
    const items: PluginListItemModel[] = [];
    if (plugins !== undefined) {
      for (let i = 0; i < plugins.length; i++) {
        items.push(wpOrgItemFromResponse(plugins[i]));
      }
    }
    return { items, page: pageNum, pages, error: httpOk(response) ? undefined : 'network_error' };
  }

  async fetchFeatured(_page: number): Promise<PluginDirectoryFetchResult> {
    const response = await wpComRestClient.getV2('plugins/featured');
    const parsed = parseJsonBody(response);
    if (parsed === undefined) {
      return { items: [], page: 1, pages: 1, error: httpOk(response) ? 'empty_response' : 'network_error' };
    }
    const rows = parsed as Object[];
    const items: PluginListItemModel[] = [];
    for (let i = 0; i < rows.length; i++) {
      items.push(wpOrgItemFromResponse(rows[i]));
    }
    return { items, page: 1, pages: 1 };
  }

  async fetchSitePlugins(site: SiteRecord): Promise<SitePluginsFetchResult> {
    const kind = WpApiRootResolver.resolveClientKind(site);
    if (kind === WpApiClientKind.WPCOM_REST) {
      const response = await wpComV12RestClient.get(`sites/${site.siteId}/plugins/`);
      const parsed = parseJsonBody(response);
      if (parsed === undefined) {
        const empty: SitePluginsFetchResult = { plugins: [], error: 'empty_response' };
        return empty;
      }
      const root = parsed as Record<string, Object>;
      const rows = root['plugins'] as Object[] | undefined;
      const plugins: SitePluginRecord[] = [];
      if (rows !== undefined) {
        for (let i = 0; i < rows.length; i++) {
          plugins.push(sitePluginFromWpCom(site, rows[i]));
        }
      }
      const wpComResult: SitePluginsFetchResult = {
        plugins: plugins,
        error: httpOk(response) ? undefined : 'network_error'
      };
      return wpComResult;
    }
    const response = await wpSiteDirectRestClient.get(site, '/wp/v2/plugins');
    const parsed = parseJsonBody(response);
    if (parsed === undefined) {
      const emptyDirect: SitePluginsFetchResult = {
        plugins: [],
        error: httpOk(response) ? 'empty_response' : 'network_error'
      };
      return emptyDirect;
    }
    const rows = parsed as Object[];
    const plugins: SitePluginRecord[] = [];
    for (let i = 0; i < rows.length; i++) {
      plugins.push(sitePluginFromWpApi(site, rows[i]));
    }
    const directResult: SitePluginsFetchResult = {
      plugins: plugins,
      error: httpOk(response) ? undefined : 'network_error'
    };
    return directResult;
  }

  async fetchWpOrgPlugin(slug: string): Promise<WpOrgPluginFetchResult> {
    const url = `https://api.wordpress.org:443/plugins/info/1.0/${encodeURIComponent(slug)}/`;
    const fieldsQuery: Record<string, string> = {} as Record<string, string>;
    fieldsQuery.fields = 'banners,icons';
    const request: WpHttpRequestOptions = {
      method: WpHttpMethod.GET,
      url: url,
      query: fieldsQuery,
      maxRetries: 3
    };
    const response = await this.transport.execute(request);
    const parsed = parseJsonBody(response);
    if (parsed === undefined) {
      return { error: 'empty_response' };
    }
    const obj = parsed as Record<string, Object>;
    const errMsg = String(obj['error'] ?? '');
    if (errMsg.length > 0) {
      return { error: 'plugin_not_found' };
    }
    const record = new WpOrgPluginRecord();
    record.slug = slug;
    record.name = String(obj['name'] ?? '');
    record.version = String(obj['version'] ?? '');
    record.rating = Number(obj['rating'] ?? 0);
    record.iconUrl = pickIcon(obj['icons'] as Object);
    const banners = obj['banners'] as Record<string, Object> | undefined;
    record.bannerUrl = String(banners?.['high'] ?? banners?.['low'] ?? '');
    record.author = String(obj['author'] ?? '');
    record.shortDescription = String(obj['short_description'] ?? '');
    const sections = obj['sections'] as Record<string, Object> | undefined;
    record.descriptionHtml = String(sections?.['description'] ?? '');
    record.installationHtml = String(sections?.['installation'] ?? '');
    record.changelogHtml = String(sections?.['changelog'] ?? '');
    record.faqHtml = String(sections?.['faq'] ?? '');
    record.tested = String(obj['tested'] ?? '');
    record.requires = String(obj['requires'] ?? '');
    record.lastUpdated = String(obj['last_updated'] ?? '');
    record.homepage = String(obj['homepage'] ?? '');
    record.downloadLink = String(obj['download_link'] ?? '');
    return { plugin: record };
  }

  async configureSitePlugin(site: SiteRecord, pluginName: string, slug: string, active: boolean,
    autoupdate: boolean): Promise<SitePluginMutationResult> {
    const kind = WpApiRootResolver.resolveClientKind(site);
    if (kind === WpApiClientKind.WPCOM_REST) {
      const encoded = encodeWpComPluginName(pluginName);
      const body: PluginConfigureBody = { active: active, autoupdate: autoupdate };
      const response = await wpComV12RestClient.post(`sites/${site.siteId}/plugins/${encoded}`, body);
      const parsed = parseJsonBody(response);
      if (parsed === undefined || !httpOk(response)) {
        return { error: 'configure_failed' };
      }
      return { plugin: sitePluginFromWpCom(site, parsed) };
    }
    const status = active ? 'active' : 'inactive';
    const statusBody: PluginStatusBody = { status: status };
    const response = await wpSiteDirectRestClient.put(site, `/wp/v2/plugins/${pluginName}`, statusBody);
    const parsed = parseJsonBody(response);
    if (parsed === undefined || !httpOk(response)) {
      return { error: 'configure_failed' };
    }
    return { plugin: sitePluginFromWpApi(site, parsed) };
  }

  async installSitePlugin(site: SiteRecord, slug: string): Promise<SitePluginMutationResult> {
    const kind = WpApiRootResolver.resolveClientKind(site);
    if (kind === WpApiClientKind.WPCOM_REST) {
      const response = await wpComV12RestClient.post(`sites/${site.siteId}/plugins/${slug}/install/`);
      const parsed = parseJsonBody(response);
      if (parsed === undefined || !httpOk(response)) {
        return { error: 'install_failed' };
      }
      return { plugin: sitePluginFromWpCom(site, parsed) };
    }
    const slugBody: PluginSlugBody = { slug: slug };
    const response = await wpSiteDirectRestClient.post(site, '/wp/v2/plugins', slugBody);
    const parsed = parseJsonBody(response);
    if (parsed === undefined || !httpOk(response)) {
      return { error: 'install_failed' };
    }
    return { plugin: sitePluginFromWpApi(site, parsed) };
  }

  async updateSitePlugin(site: SiteRecord, pluginName: string, _slug: string): Promise<SitePluginMutationResult> {
    const kind = WpApiRootResolver.resolveClientKind(site);
    if (kind !== WpApiClientKind.WPCOM_REST) {
      return { error: 'update_unavailable' };
    }
    const encoded = encodeWpComPluginName(pluginName);
    const response = await wpComV12RestClient.post(`sites/${site.siteId}/plugins/${encoded}/update/`);
    const parsed = parseJsonBody(response);
    if (parsed === undefined || !httpOk(response)) {
      return { error: 'update_failed' };
    }
    return { plugin: sitePluginFromWpCom(site, parsed) };
  }

  async deleteSitePlugin(site: SiteRecord, pluginName: string, _slug: string): Promise<SitePluginDeleteResult> {
    const kind = WpApiRootResolver.resolveClientKind(site);
    if (kind === WpApiClientKind.WPCOM_REST) {
      const encoded = encodeWpComPluginName(pluginName);
      const response = await wpComV12RestClient.post(`sites/${site.siteId}/plugins/${encoded}/delete/`);
      return { ok: httpOk(response), error: httpOk(response) ? undefined : 'delete_failed' };
    }
    const response = await wpSiteDirectRestClient.delete(site, `/wp/v2/plugins/${pluginName}`);
    return { ok: httpOk(response), error: httpOk(response) ? undefined : 'delete_failed' };
  }
}

export const wpPluginNetworkClient: WpPluginNetworkClient = new WpPluginNetworkClient();