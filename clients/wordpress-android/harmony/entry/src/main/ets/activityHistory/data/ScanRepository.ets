import { SiteRecord } from '../../persistence/model/SiteRecord';
import { ScanStateRecord, ThreatRecord } from '../../persistence/model/ThreatRecord';
import { scanPersistence } from '../../persistence/ScanPersistence';
import { RemoteScanPayload, scanRestService } from './ScanRestService';
import { WpNetworkMonitor } from '../../connectivity/WpNetworkMonitor';

const POLL_SCAN_MS: number = 1000;
const START_SCAN_DELAY_MS: number = 5000;
const RETRY_DELAY_MS: number = 300;

function sleep(ms: number): Promise<void> {
  return new Promise((resolve) => setTimeout(resolve, ms));
}

export interface CachedScanLoad {
  state?: ScanStateRecord;
  threats: ThreatRecord[];
}

export class ScanRepository {
  async loadCachedScan(localSiteId: number): Promise<CachedScanLoad> {
    const state = await scanPersistence.getScanState(localSiteId);
    const threats = await scanPersistence.listThreatsForSite(localSiteId);
    const loaded: CachedScanLoad = { state, threats };
    return loaded;
  }

  async fetchAndCacheScan(site: SiteRecord, maxAttempts: number = 3): Promise<RemoteScanResult> {
    const online = await WpNetworkMonitor.isNetworkAvailable();
    if (!online) {
      return { kind: 'offline' };
    }
    let attempt = 0;
    while (attempt < maxAttempts) {
      try {
        const remote = await scanRestService.fetchScanState(site.siteId, site.localId);
        if (remote === undefined) {
          attempt++;
          await sleep(RETRY_DELAY_MS * (attempt + 1));
          continue;
        }
        const stateRecord: ScanStateRecord = {
          localSiteId: site.localId,
          remoteSiteId: site.siteId,
          state: remote.state,
          startDate: Date.now(),
          duration: 0,
          progress: remote.progress,
          reason: remote.reason,
          error: '',
          initial: false,
          hasCloud: remote.hasCloud,
          hasValidCredentials: remote.hasValidCredentials
        };
        const activeThreats = remote.threats.filter((t: ThreatRecord) => {
          const st = t.status.toLowerCase();
          return st === 'current' || st === 'fixed' || st === 'ignored';
        });
        await scanPersistence.replaceScanState(stateRecord, activeThreats);
        return { kind: 'ok', payload: remote };
      } catch (_e) {
        attempt++;
        await sleep(RETRY_DELAY_MS * (attempt + 1));
      }
    }
    return { kind: 'error' };
  }

  async pollWhileScanning(site: SiteRecord, userStarted: boolean): Promise<RemoteScanResult> {
    if (userStarted) {
      await sleep(START_SCAN_DELAY_MS);
    }
    for (;;) {
      const result = await this.fetchAndCacheScan(site, 3);
      if (result.kind !== 'ok' || result.payload === undefined) {
        return result;
      }
      if (result.payload.state !== 'SCANNING') {
        return result;
      }
      await sleep(POLL_SCAN_MS);
    }
  }

  async startScan(site: SiteRecord): Promise<boolean> {
    const online = await WpNetworkMonitor.isNetworkAvailable();
    if (!online) {
      return false;
    }
    await scanPersistence.upsertScanningState(site.localId, site.siteId);
    return await scanRestService.enqueueScan(site.siteId);
  }

  async fixAllFixable(site: SiteRecord, threatIds: number[]): Promise<boolean> {
    const online = await WpNetworkMonitor.isNetworkAvailable();
    if (!online || threatIds.length === 0) {
      return false;
    }
    return await scanRestService.fixThreats(site.siteId, threatIds);
  }

  async getThreat(threatId: number): Promise<ThreatRecord | undefined> {
    return await scanPersistence.getThreatById(threatId);
  }

  async fixThreat(site: SiteRecord, threatId: number): Promise<boolean> {
    const online = await WpNetworkMonitor.isNetworkAvailable();
    if (!online) {
      return false;
    }
    return await scanRestService.fixSingleThreat(site.siteId, threatId);
  }

  async ignoreThreat(site: SiteRecord, threatId: number): Promise<boolean> {
    const online = await WpNetworkMonitor.isNetworkAvailable();
    if (!online) {
      return false;
    }
    return await scanRestService.ignoreThreat(site.siteId, threatId);
  }

  async fetchScanHistory(site: SiteRecord): Promise<HistoryFetchResult> {
    const online = await WpNetworkMonitor.isNetworkAvailable();
    if (!online) {
      return { kind: 'offline' };
    }
    try {
      const threats = await scanRestService.fetchScanHistory(site.siteId, site.localId);
      await scanPersistence.replaceHistoryThreats(site.localId, site.siteId, threats);
      return { kind: 'ok', threats };
    } catch (_e) {
      return { kind: 'error' };
    }
  }
}

export interface RemoteScanResult {
  kind: 'ok' | 'offline' | 'error';
  payload?: RemoteScanPayload;
}

export interface HistoryFetchResult {
  kind: 'ok' | 'offline' | 'error';
  threats?: ThreatRecord[];
}

export const scanRepository: ScanRepository = new ScanRepository();