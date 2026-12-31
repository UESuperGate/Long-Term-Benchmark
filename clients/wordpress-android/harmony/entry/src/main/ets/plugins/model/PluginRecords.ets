export enum PluginDirectoryType {
  SITE = 'SITE',
  FEATURED = 'FEATURED',
  POPULAR = 'popular',
  NEW = 'new',
  SEARCH = 'SEARCH'
}

export enum PluginListRouteType {
  SITE = 'site',
  FEATURED = 'featured',
  POPULAR = 'popular',
  NEW = 'new',
  SEARCH = 'search'
}

export class PluginListItemModel {
  slug: string = '';
  name: string = '';
  displayName: string = '';
  authorName: string = '';
  iconUrl: string = '';
  isInstalled: boolean = false;
  isActive: boolean = false;
  isAutoUpdateEnabled: boolean = false;
  installedVersion: string = '';
  wpOrgVersion: string = '';
  rating: number = 0;
  pluginName: string = '';
}

export class SitePluginRecord {
  localId: number = 0;
  localSiteId: number = 0;
  name: string = '';
  displayName: string = '';
  slug: string = '';
  version: string = '';
  description: string = '';
  authorName: string = '';
  authorUrl: string = '';
  pluginUrl: string = '';
  iconUrl: string = '';
  isActive: boolean = false;
  isAutoUpdateEnabled: boolean = false;
}

export class WpOrgPluginRecord {
  slug: string = '';
  name: string = '';
  version: string = '';
  rating: number = 0;
  iconUrl: string = '';
  bannerUrl: string = '';
  author: string = '';
  shortDescription: string = '';
  descriptionHtml: string = '';
  installationHtml: string = '';
  changelogHtml: string = '';
  faqHtml: string = '';
  tested: string = '';
  requires: string = '';
  lastUpdated: string = '';
  homepage: string = '';
  downloadLink: string = '';
}