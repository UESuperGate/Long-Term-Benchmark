import { SiteRouteParams } from '../../sites/repository/SiteRepository';

/** Subset of FluxC ThemeModel — libs/fluxc/model/ThemeModel.java */
export interface ThemeRecord {
  localId: number;
  localSiteId: number;
  themeId: string;
  name: string;
  description: string;
  slug: string;
  version: string;
  authorName: string;
  authorUrl: string;
  themeUrl: string;
  screenshotUrl: string;
  demoUrl: string;
  downloadUrl: string;
  stylesheet: string;
  currency: string;
  priceText: string;
  free: boolean;
  active: boolean;
  autoUpdate: boolean;
  autoUpdateTranslation: boolean;
  wpComTheme: boolean;
  externalTheme: boolean;
  mobileFriendlyCategory: string;
}

export type ThemeWebActionType = 'PREVIEW' | 'DEMO' | 'DETAILS' | 'SUPPORT';

export interface ThemeWebRouteParams extends SiteRouteParams {
  themeId: string;
  actionType: ThemeWebActionType;
  themeJson?: string;
}