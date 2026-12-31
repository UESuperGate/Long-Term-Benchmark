import { SiteSharingSettingsModel } from '../model/PublicizeModels';

const cacheBySite: Map<number, SiteSharingSettingsModel> = new Map();

export class SiteSharingSettingsCache {
  static getLocal(siteId: number): SiteSharingSettingsModel | undefined {
    return cacheBySite.get(siteId);
  }

  static put(siteId: number, settings: SiteSharingSettingsModel): void {
    cacheBySite.set(siteId, settings);
  }
}