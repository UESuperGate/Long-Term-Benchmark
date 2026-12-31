import { appPreferencesStore } from '../../persistence/AppPreferencesStore';

export interface SiteCredentialRecord {
  localSiteId: number;
  siteUrl: string;
  apiRoot: string;
  username: string;
  loginPassword: string;
  applicationPassword: string;
}

const KEY_SITE_CREDS: string = 'site_credentials_json';

export class SiteCredentialsStore {
  async loadAll(): Promise<SiteCredentialRecord[]> {
    const raw = await appPreferencesStore.getString(KEY_SITE_CREDS, '[]');
    try {
      const items = JSON.parse(raw) as SiteCredentialRecord[];
      return Array.isArray(items) ? items : [];
    } catch (_e) {
      return [];
    }
  }

  async saveAll(items: SiteCredentialRecord[]): Promise<void> {
    await appPreferencesStore.setString(KEY_SITE_CREDS, JSON.stringify(items));
  }

  async findByUrl(siteUrl: string): Promise<SiteCredentialRecord | undefined> {
    const normalized = siteUrl.trim().replace(/\/$/, '').toLowerCase();
    const items = await this.loadAll();
    return items.find((item) => item.siteUrl.trim().replace(/\/$/, '').toLowerCase() === normalized);
  }

  async upsert(record: SiteCredentialRecord): Promise<boolean> {
    const items = await this.loadAll();
    let found = false;
    for (let i = 0; i < items.length; i++) {
      if (items[i].localSiteId === record.localSiteId || items[i].siteUrl === record.siteUrl) {
        items[i] = record;
        found = true;
        break;
      }
    }
    if (!found) {
      items.push(record);
    }
    await this.saveAll(items);
    return true;
  }
}

export const siteCredentialsStore: SiteCredentialsStore = new SiteCredentialsStore();