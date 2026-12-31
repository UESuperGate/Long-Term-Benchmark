import { connection } from '@kit.NetworkKit';
import { wordPressRdbStore } from '../../persistence/WordPressRdbStore';
import { pluginPersistence } from '../../persistence/PluginPersistence';
import { SiteContextStore } from '../../persistence/SiteContextStore';
import { SiteRecord } from '../../persistence/model/SiteRecord';
import { wpPluginNetworkClient } from '../data/WpPluginNetworkClient';
import { WpApiClientKind, WpApiRootResolver } from '../../connectivity/WpApiRootResolver';
import {
  PluginDirectoryType,
  PluginListItemModel,
  PluginListRouteType,
  SitePluginRecord,
  WpOrgPluginRecord
} from '../model/PluginRecords';

export interface PluginDetailLoadResult {
  wpOrg?: WpOrgPluginRecord;
  site?: SitePluginRecord;
  error?: string;
}

const SEARCH_DEBOUNCE_MS: number = 250;
const MIN_SEARCH_LEN: number = 2;

@ObservedV2
export class PluginBucketState {
  @Trace items: PluginListItemModel[] = [];
  @Trace loading: boolean = false;
  @Trace loadingMore: boolean = false;
  @Trace error: string = '';
  @Trace canLoadMore: boolean = false;
  @Trace page: number = 1;
  @Trace ready: boolean = false;
}

function isOnline(): boolean {
  try {
    const netHandle = connection.getDefaultNetSync();
    return connection.getNetCapabilitiesSync(netHandle) !== undefined;
  } catch (_e) {
    return true;
  }
}

function mergeInstalledFlags(items: PluginListItemModel[], installed: SitePluginRecord[]): PluginListItemModel[] {
  const bySlug = new Map<string, SitePluginRecord>();
  for (let i = 0; i < installed.length; i++) {
    bySlug.set(installed[i].slug, installed[i]);
  }
  const out: PluginListItemModel[] = [];
  for (let i = 0; i < items.length; i++) {
    const clone = items[i];
    const sitePlugin = bySlug.get(clone.slug);
    if (sitePlugin !== undefined) {
      clone.isInstalled = true;
      clone.isActive = sitePlugin.isActive;
      clone.isAutoUpdateEnabled = sitePlugin.isAutoUpdateEnabled;
      clone.installedVersion = sitePlugin.version;
      clone.pluginName = sitePlugin.name;
    }
    out.push(clone);
  }
  return out;
}

function sitePluginsToListItems(plugins: SitePluginRecord[]): PluginListItemModel[] {
  return plugins.map((p: SitePluginRecord) => {
    const item = new PluginListItemModel();
    item.slug = p.slug;
    item.name = p.displayName;
    item.displayName = p.displayName;
    item.authorName = p.authorName;
    item.iconUrl = p.iconUrl;
    item.isInstalled = true;
    item.isActive = p.isActive;
    item.isAutoUpdateEnabled = p.isAutoUpdateEnabled;
    item.installedVersion = p.version;
    item.pluginName = p.name;
    return item;
  });
}

@ObservedV2
export class PluginStoreService {
  readonly sitePlugins: PluginBucketState = new PluginBucketState();
  readonly featured: PluginBucketState = new PluginBucketState();
  readonly popular: PluginBucketState = new PluginBucketState();
  readonly recent: PluginBucketState = new PluginBucketState();
  readonly search: PluginBucketState = new PluginBucketState();
  @Trace searchQuery: string = '';
  private searchTimer: number = -1;
  private pendingSearchTerm: string = '';
  private siteInstalled: SitePluginRecord[] = [];
  private started: boolean = false;
  wpOrgDetailCache: Map<string, WpOrgPluginRecord> = new Map();

  bucketForType(type: PluginDirectoryType): PluginBucketState {
    switch (type) {
      case PluginDirectoryType.SITE:
        return this.sitePlugins;
      case PluginDirectoryType.FEATURED:
        return this.featured;
      case PluginDirectoryType.POPULAR:
        return this.popular;
      case PluginDirectoryType.NEW:
        return this.recent;
      default:
        return this.search;
    }
  }

  routeToDirectory(type: PluginListRouteType): PluginDirectoryType {
    switch (type) {
      case PluginListRouteType.SITE:
        return PluginDirectoryType.SITE;
      case PluginListRouteType.FEATURED:
        return PluginDirectoryType.FEATURED;
      case PluginListRouteType.POPULAR:
        return PluginDirectoryType.POPULAR;
      case PluginListRouteType.NEW:
        return PluginDirectoryType.NEW;
      default:
        return PluginDirectoryType.SEARCH;
    }
  }

  async hydrateSitePluginsFromDb(site: SiteRecord): Promise<void> {
    const store = wordPressRdbStore.rdb();
    this.siteInstalled = await pluginPersistence.listSitePlugins(store, site.localId);
    this.sitePlugins.items = sitePluginsToListItems(this.siteInstalled);
    this.sitePlugins.ready = this.sitePlugins.items.length > 0;
  }

  async start(site?: SiteRecord): Promise<void> {
    if (this.started) {
      return;
    }
    const active = site ?? SiteContextStore.getActiveSite();
    if (active === undefined) {
      return;
    }
    await this.hydrateSitePluginsFromDb(active);
    await this.fetchDirectory(PluginDirectoryType.FEATURED, false, active);
    await this.fetchDirectory(PluginDirectoryType.POPULAR, false, active);
    await this.fetchDirectory(PluginDirectoryType.NEW, false, active);
    await this.fetchDirectory(PluginDirectoryType.SITE, false, active);
    this.started = true;
  }

  shouldSkipSitePlugins(_site: SiteRecord): boolean {
    return false;
  }

  async fetchDirectory(type: PluginDirectoryType, loadMore: boolean, site?: SiteRecord): Promise<void> {
    const active = site ?? SiteContextStore.getActiveSite();
    if (active === undefined) {
      return;
    }
    const bucket = this.bucketForType(type);
    if (type === PluginDirectoryType.SITE && this.shouldSkipSitePlugins(active)) {
      bucket.ready = true;
      return;
    }
    if (loadMore && !bucket.canLoadMore) {
      return;
    }
    if (!loadMore && bucket.loading) {
      return;
    }
    bucket.loading = !loadMore;
    bucket.loadingMore = loadMore;
    if (!isOnline() && !loadMore) {
      bucket.loading = false;
      bucket.loadingMore = false;
      if (bucket.items.length > 0) {
        bucket.error = '';
      }
      return;
    }
    const nextPage = loadMore ? bucket.page + 1 : 1;
    try {
      if (type === PluginDirectoryType.SITE) {
        const result = await wpPluginNetworkClient.fetchSitePlugins(active);
        if (result.error !== undefined && bucket.items.length === 0) {
          bucket.error = result.error;
        } else if (result.error === undefined) {
          const store = wordPressRdbStore.rdb();
          await pluginPersistence.deleteSitePlugins(store, active.localId);
          for (let i = 0; i < result.plugins.length; i++) {
            await pluginPersistence.insertSitePlugin(store, result.plugins[i]);
          }
          this.siteInstalled = result.plugins;
          bucket.items = sitePluginsToListItems(result.plugins);
          bucket.error = '';
        }
        bucket.canLoadMore = false;
        bucket.page = 1;
        bucket.ready = true;
        return;
      }
      const fetchResult = await wpPluginNetworkClient.fetchWpOrgDirectory(type, nextPage);
      if (fetchResult.error !== undefined && bucket.items.length === 0) {
        bucket.error = fetchResult.error;
      } else {
        const merged = mergeInstalledFlags(fetchResult.items, this.siteInstalled);
        if (loadMore) {
          bucket.items = bucket.items.concat(merged);
        } else {
          bucket.items = merged;
          const store = wordPressRdbStore.rdb();
          const dirKey = type === PluginDirectoryType.FEATURED ? 'FEATURED' :
            (type === PluginDirectoryType.POPULAR ? 'POPULAR' : 'NEW');
          await pluginPersistence.replaceDirectoryPage(store, dirKey, nextPage,
            merged.map((m: PluginListItemModel) => m.slug), true);
          for (let i = 0; i < merged.length; i++) {
            await pluginPersistence.upsertWpOrgInfo(store, merged[i].slug, merged[i].name,
              merged[i].wpOrgVersion, String(merged[i].rating), merged[i].iconUrl);
          }
        }
        bucket.error = merged.length === 0 && !loadMore ? '' : bucket.error;
      }
      bucket.page = fetchResult.page;
      bucket.canLoadMore = fetchResult.page < fetchResult.pages;
      bucket.ready = true;
    } finally {
      bucket.loading = false;
      bucket.loadingMore = false;
    }
  }

  scheduleSearch(term: string, site?: SiteRecord): void {
    this.pendingSearchTerm = term;
    this.searchQuery = term;
    if (this.searchTimer >= 0) {
      clearTimeout(this.searchTimer);
    }
    if (term.trim().length < MIN_SEARCH_LEN) {
      this.search.items = [];
      this.search.error = '';
      this.search.ready = term.length === 0;
      return;
    }
    this.searchTimer = setTimeout(() => {
      if (this.pendingSearchTerm === this.searchQuery) {
        this.executeSearch(this.searchQuery, site);
      }
    }, SEARCH_DEBOUNCE_MS) as number;
  }

  async executeSearch(term: string, site?: SiteRecord): Promise<void> {
    if (term.trim().length < MIN_SEARCH_LEN) {
      return;
    }
    const active = site ?? SiteContextStore.getActiveSite();
    this.search.loading = true;
  try {
      if (!isOnline()) {
        this.search.error = 'offline';
        return;
      }
      const result = await wpPluginNetworkClient.searchWpOrg(term.trim(), 1);
      if (result.error !== undefined) {
        this.search.error = result.error;
        this.search.items = [];
      } else {
        this.search.items = mergeInstalledFlags(result.items, this.siteInstalled);
        this.search.error = '';
      }
      this.search.canLoadMore = false;
      this.search.page = 1;
      this.search.ready = true;
    } finally {
      this.search.loading = false;
    }
  }

  clearSearch(): void {
    this.searchQuery = '';
    this.pendingSearchTerm = '';
    this.search.items = [];
    this.search.error = '';
    this.search.ready = false;
    if (this.searchTimer >= 0) {
      clearTimeout(this.searchTimer);
      this.searchTimer = -1;
    }
  }

  async loadPluginDetail(slug: string, pluginName: string): Promise<PluginDetailLoadResult> {
    const site = SiteContextStore.getActiveSite();
    if (site === undefined) {
      const noSite: PluginDetailLoadResult = { error: 'no_site' };
      return noSite;
    }
    const cached = this.wpOrgDetailCache.get(slug);
    let wpOrg = cached;
    if (wpOrg === undefined) {
      const fetched = await wpPluginNetworkClient.fetchWpOrgPlugin(slug);
      if (fetched.error !== undefined) {
        const fetchErr: PluginDetailLoadResult = { error: fetched.error };
        return fetchErr;
      }
      wpOrg = fetched.plugin;
      if (wpOrg !== undefined) {
        this.wpOrgDetailCache.set(slug, wpOrg);
      }
    }
    let sitePlugin = await pluginPersistence.getSitePluginBySlug(wordPressRdbStore.rdb(), site.localId, slug);
    if (sitePlugin === undefined && pluginName.length > 0) {
      sitePlugin = this.siteInstalled.find((p: SitePluginRecord) => p.name === pluginName);
    }
    const loaded: PluginDetailLoadResult = { wpOrg, site: sitePlugin };
    return loaded;
  }

  async configurePlugin(site: SiteRecord, pluginName: string, slug: string, active: boolean,
    autoupdate: boolean): Promise<string | undefined> {
    if (!isOnline()) {
      return 'offline';
    }
    const result = await wpPluginNetworkClient.configureSitePlugin(site, pluginName, slug, active, autoupdate);
    if (result.error !== undefined || result.plugin === undefined) {
      return result.error ?? 'configure_failed';
    }
    const store = wordPressRdbStore.rdb();
    await pluginPersistence.deleteSitePluginBySlug(store, site.localId, slug);
    await pluginPersistence.insertSitePlugin(store, result.plugin);
    await this.hydrateSitePluginsFromDb(site);
    return undefined;
  }

  async installPlugin(site: SiteRecord, slug: string): Promise<string | undefined> {
    if (!isOnline()) {
      return 'offline';
    }
    const result = await wpPluginNetworkClient.installSitePlugin(site, slug);
    if (result.error !== undefined || result.plugin === undefined) {
      return result.error ?? 'install_failed';
    }
    const store = wordPressRdbStore.rdb();
    await pluginPersistence.insertSitePlugin(store, result.plugin);
    await this.hydrateSitePluginsFromDb(site);
    const kind = WpApiRootResolver.resolveClientKind(site);
    if (kind === WpApiClientKind.WPCOM_REST) {
      await new Promise<void>((resolve) => setTimeout(resolve, 1000));
      await wpPluginNetworkClient.configureSitePlugin(site, result.plugin.name, slug, true, true);
    }
    return undefined;
  }

  async updatePlugin(site: SiteRecord, pluginName: string, slug: string): Promise<string | undefined> {
    if (!isOnline()) {
      return 'offline';
    }
    const result = await wpPluginNetworkClient.updateSitePlugin(site, pluginName, slug);
    if (result.error !== undefined) {
      return result.error;
    }
    if (result.plugin !== undefined) {
      const store = wordPressRdbStore.rdb();
      await pluginPersistence.deleteSitePluginBySlug(store, site.localId, slug);
      await pluginPersistence.insertSitePlugin(store, result.plugin);
      await this.hydrateSitePluginsFromDb(site);
    }
    return undefined;
  }

  async removePlugin(site: SiteRecord, pluginName: string, slug: string): Promise<string | undefined> {
    if (!isOnline()) {
      return 'offline';
    }
    if (pluginName.length > 0) {
      const deactivate = await wpPluginNetworkClient.configureSitePlugin(site, pluginName, slug, false, false);
      if (deactivate.error !== undefined) {
        return deactivate.error;
      }
    }
    const del = await wpPluginNetworkClient.deleteSitePlugin(site, pluginName, slug);
    if (!del.ok) {
      return del.error ?? 'delete_failed';
    }
    await pluginPersistence.deleteSitePluginBySlug(wordPressRdbStore.rdb(), site.localId, slug);
    await this.hydrateSitePluginsFromDb(site);
    return undefined;
  }
}

export const pluginStoreService: PluginStoreService = new PluginStoreService();