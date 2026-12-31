import { bundleManager } from '@kit.AbilityKit';
import { WpHttpTransport } from '../../connectivity/WpHttpTransport';
import { WpComAuthProvider } from '../../connectivity/WpComAuthProvider';
import { WpHttpMethod } from '../../connectivity/model/WpNetworkTypes';
import { WpNetworkMonitor } from '../../connectivity/WpNetworkMonitor';

const REST_V2_BASE: string = 'https://public-api.wordpress.com/rest/v2/';

export interface ShareTemplate {
  message: string;
  link: string;
}

export class UnifiedAboutRepository {
  async readAppVersion(): Promise<string> {
    try {
      const info = await bundleManager.getBundleInfoForSelf(bundleManager.BundleFlag.GET_BUNDLE_INFO_WITH_METADATA);
      return info.versionName ?? '';
    } catch (_e) {
      return '';
    }
  }

  async fetchShareTemplate(appSlug: string, locale: string): Promise<ShareTemplate> {
    const fallbackLink = appSlug === 'jetpack' ? 'https://jetpack.com/app' : 'https://apps.wordpress.com/';
    const online = await WpNetworkMonitor.isNetworkAvailable();
    if (!online) {
      return { message: '', link: fallbackLink };
    }
    const url =
      `${REST_V2_BASE}mobile/share-app-link?app=${encodeURIComponent(appSlug)}&locale=${encodeURIComponent(locale)}`;
    const response = await WpHttpTransport.getShared().execute({
      method: WpHttpMethod.GET,
      url,
      auth: WpComAuthProvider.resolveAuth(),
      attachLocale: false
    });
    if (response.code < 200 || response.code >= 300) {
      return { message: '', link: fallbackLink };
    }
    try {
      const json = JSON.parse(response.body) as Record<string, Object>;
      const name = String(json['name'] ?? '');
      if (name.length > 0 && name !== appSlug) {
        return { message: '', link: fallbackLink };
      }
      return {
        message: String(json['message'] ?? ''),
        link: String(json['link'] ?? fallbackLink)
      };
    } catch (_e) {
      return { message: '', link: fallbackLink };
    }
  }
}

export const unifiedAboutRepository: UnifiedAboutRepository = new UnifiedAboutRepository();