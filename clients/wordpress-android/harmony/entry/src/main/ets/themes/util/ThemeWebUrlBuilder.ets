import { ThemeRecord, ThemeWebActionType } from '../model/ThemeRecord';
import { JetpackSiteSnapshot } from '../../sites/repository/SiteRepository';

const THEME_DOMAIN_PUBLIC: string = 'pub';
const THEME_DOMAIN_PREMIUM: string = 'premium';
const THEME_URL_DEMO_PARAMETER: string = 'demo=true&iframe=true&theme_preview=true';
function siteHost(siteUrl: string): string {
  const match = siteUrl.match(/^https?:\/\/([^/?#]+)/i);
  return match ? match[1] : siteUrl;
}

function adminUrl(siteUrl: string): string {
  const base = siteUrl.endsWith('/') ? siteUrl.substring(0, siteUrl.length - 1) : siteUrl;
  return `${base}/wp-admin/`;
}

export function customizerIdentifier(site: JetpackSiteSnapshot, theme: ThemeRecord): string | undefined {
  if (site.isJetpackConnected) {
    return theme.themeId.length > 0 ? theme.themeId : undefined;
  }
  return theme.stylesheet.length > 0 ? theme.stylesheet : undefined;
}

export function buildThemeWebUrl(
  site: JetpackSiteSnapshot,
  theme: ThemeRecord,
  type: ThemeWebActionType,
  isPremium: boolean
): string | undefined {
  if (theme.wpComTheme) {
    switch (type) {
      case 'PREVIEW': {
        const domain = isPremium ? THEME_DOMAIN_PREMIUM : THEME_DOMAIN_PUBLIC;
        return `https://wordpress.com/customize/${siteHost(site.url)}?theme=${domain}/${theme.themeId}&hide_close=true`;
      }
      case 'DEMO': {
        const demo = theme.demoUrl;
        if (demo.length === 0) {
          return undefined;
        }
        if (demo.includes('?')) {
          return `${demo}&${THEME_URL_DEMO_PARAMETER}`;
        }
        return `${demo}?${THEME_URL_DEMO_PARAMETER}`;
      }
      case 'DETAILS':
        return `https://wordpress.com/theme/${theme.themeId}/?preview=true&iframe=true`;
      case 'SUPPORT':
        return `https://wordpress.com/theme/${theme.themeId}/support/?preview=true&iframe=true`;
      default:
        return undefined;
    }
  }
  const admin = adminUrl(site.url);
  switch (type) {
    case 'PREVIEW': {
      const id = customizerIdentifier(site, theme);
      if (id === undefined) {
        return undefined;
      }
      return `${admin}customize.php?theme=${id}`;
    }
    case 'DEMO':
      return `${admin}themes.php?theme=${theme.themeId}`;
    case 'DETAILS':
    case 'SUPPORT':
      return theme.themeUrl.length > 0 ? theme.themeUrl : undefined;
    default:
      return undefined;
  }
}

export function normalizeScreenshotUrl(url: string): string {
  if (url.startsWith('//')) {
    return `https:${url}`;
  }
  if (url.length > 0 && !url.startsWith('http://') && !url.startsWith('https://')) {
    return `https://${url}`;
  }
  return url;
}

export function screenshotUrlWithWidth(url: string, width: number): string {
  const normalized = normalizeScreenshotUrl(url);
  if (normalized.length === 0) {
    return normalized;
  }
  const param = `w=${width}`;
  if (normalized.includes('?')) {
    return `${normalized}&${param}`;
  }
  return `${normalized}?${param}`;
}