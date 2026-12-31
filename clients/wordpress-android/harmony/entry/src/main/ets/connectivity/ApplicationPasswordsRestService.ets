import { SiteRecord } from '../persistence/model/SiteRecord';
import { ApplicationPasswordRecord } from '../accounts/model/ApplicationPasswordsListPage2/ApplicationPasswordRecord';
import { wpSiteDirectRestClient } from './WpSiteDirectRestClient';
import { WpNetworkError } from './model/WpNetworkTypes';

export type ApplicationPasswordsFetchResult =
  | { ok: true; items: ApplicationPasswordRecord[] }
  | { ok: false; kind: 'auth' | 'timeout' | 'error'; message: string };

interface WpUserMe {
  id: number;
}

interface WpApplicationPasswordJson {
  uuid: string;
  name: string;
  created: string;
  last_used?: string | null;
  app_id?: string;
  last_ip?: string | null;
}

export class ApplicationPasswordsRestService {
  static async fetchAll(site: SiteRecord): Promise<ApplicationPasswordsFetchResult> {
    try {
      const meResp = await wpSiteDirectRestClient.get(site, '/wp/v2/users/me', { context: 'view' });
      if (meResp.statusCode === 401 || meResp.statusCode === 403) {
        return { ok: false, kind: 'auth', message: `HTTP ${meResp.statusCode}` };
      }
      if (meResp.statusCode < 200 || meResp.statusCode >= 300) {
        return { ok: false, kind: 'error', message: `users/me HTTP ${meResp.statusCode}` };
      }
      const me = JSON.parse(meResp.body) as WpUserMe;
      const listResp = await wpSiteDirectRestClient.get(
        site,
        `/wp/v2/users/${me.id}/application-passwords`,
        { context: 'view' }
      );
      if (listResp.statusCode < 200 || listResp.statusCode >= 300) {
        return { ok: false, kind: 'error', message: `application-passwords HTTP ${listResp.statusCode}` };
      }
      const raw = JSON.parse(listResp.body) as WpApplicationPasswordJson[];
      const items: ApplicationPasswordRecord[] = raw.map((row) => ({
        uuid: row.uuid,
        name: row.name,
        createdIso: row.created,
        lastUsedIso: row.last_used === null || row.last_used === undefined ? undefined : row.last_used,
        appId: row.app_id,
        lastIp: row.last_ip === null || row.last_ip === undefined ? undefined : row.last_ip
      }));
      return { ok: true, items };
    } catch (error) {
      if (error instanceof WpNetworkError) {
        const isTimeout = (error.message ?? '').toLowerCase().includes('timeout');
        return {
          ok: false,
          kind: isTimeout ? 'timeout' : 'error',
          message: error.message
        };
      }
      return { ok: false, kind: 'error', message: String(error) };
    }
  }
}