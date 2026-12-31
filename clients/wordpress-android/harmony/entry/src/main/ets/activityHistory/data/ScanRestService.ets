import { wpComRestClient } from '../../connectivity/WpComRestClient';
import { WpHttpResponse } from '../../connectivity/model/WpNetworkTypes';
import { ThreatRecord } from '../../persistence/model/ThreatRecord';

interface EmptyJsonBody {
}

interface IgnoreThreatBody {
  ignore: string;
}

function stringForm(): Record<string, string> {
  return {} as Record<string, string>;
}

export interface RemoteScanPayload {
  state: string;
  reason: string;
  hasCloud: boolean;
  hasValidCredentials: boolean;
  progress: number;
  threats: ThreatRecord[];
}

function parseThreat(obj: Record<string, Object>, localSiteId: number, remoteSiteId: number): ThreatRecord | undefined {
  const id = Number(obj['id'] ?? obj['threat_id'] ?? 0);
  const signature = String(obj['signature'] ?? '');
  const description = String(obj['description'] ?? '');
  const status = String(obj['status'] ?? obj['current_status'] ?? '').toLowerCase();
  const firstDetected = Number(obj['first_detected'] ?? obj['firstDetected'] ?? 0);
  if (id <= 0 || signature.length === 0 || description.length === 0 || status.length === 0) {
    return undefined;
  }
  const fixable = obj['fixable'] as Record<string, Object> | undefined;
  return {
    localId: 0,
    localSiteId,
    remoteSiteId,
    threatId: id,
    signature,
    description,
    status,
    firstDetected,
    fixedOn: Number(obj['fixed_on'] ?? obj['fixedOn'] ?? 0),
    fixableFixer: fixable !== undefined ? String(fixable['fixer'] ?? '') : '',
    fixableTarget: fixable !== undefined ? String(fixable['target'] ?? '') : '',
    fileName: String(obj['filename'] ?? obj['file_name'] ?? ''),
    diff: String(obj['diff'] ?? ''),
    extension: obj['extension'] !== undefined ? JSON.stringify(obj['extension']) : '',
    rows: obj['rows'] !== undefined ? JSON.stringify(obj['rows']) : '',
    context: obj['context'] !== undefined ? JSON.stringify(obj['context']) : ''
  };
}

function parseScanBody(body: string, localSiteId: number, remoteSiteId: number): RemoteScanPayload | undefined {
  try {
    const json = JSON.parse(body) as Record<string, Object>;
    const state = String(json['state'] ?? 'unknown').toUpperCase();
    const reason = String(json['reason'] ?? '');
    const hasCloud = json['has_cloud'] === true;
    const credentials = json['credentials'] as Array<Record<string, Object>> | undefined;
    let hasValidCredentials = false;
    if (credentials !== undefined && credentials.length > 0) {
      hasValidCredentials = credentials[0]['still_valid'] === true;
    }
    const current = json['current'] as Record<string, Object> | undefined;
    const progress = current !== undefined ? Number(current['progress'] ?? 0) : 0;
    const threatsRaw = json['threats'] as Array<Record<string, Object>> | undefined;
    const threats: ThreatRecord[] = [];
    if (threatsRaw !== undefined) {
      for (let i = 0; i < threatsRaw.length; i++) {
        const parsed = parseThreat(threatsRaw[i], localSiteId, remoteSiteId);
        if (parsed !== undefined) {
          threats.push(parsed);
        }
      }
    }
    return { state, reason, hasCloud, hasValidCredentials, progress, threats };
  } catch (_e) {
    return undefined;
  }
}

export class ScanRestService {
  async fetchScanState(remoteSiteId: number, localSiteId: number): Promise<RemoteScanPayload | undefined> {
    const path = `sites/${remoteSiteId}/scan/`;
    const response: WpHttpResponse = await wpComRestClient.getV2(path);
    if (response.code < 200 || response.code >= 300) {
      return undefined;
    }
    return parseScanBody(response.body, localSiteId, remoteSiteId);
  }

  async enqueueScan(remoteSiteId: number): Promise<boolean> {
    const path = `sites/${remoteSiteId}/scan/enqueue/`;
    const emptyBody: EmptyJsonBody = {};
    const response = await wpComRestClient.postV2(path, emptyBody);
    if (response.code < 200 || response.code >= 300) {
      return false;
    }
    try {
      const json = JSON.parse(response.body) as Record<string, Object>;
      if (json['success'] === false && json['error'] !== undefined) {
        return false;
      }
      return true;
    } catch (_e) {
      return true;
    }
  }

  async fixThreats(remoteSiteId: number, threatIds: number[]): Promise<boolean> {
    const form = stringForm();
    for (let i = 0; i < threatIds.length; i++) {
      const key = `threat_ids[${i}]`;
      form[key] = String(threatIds[i]);
    }
    const path = `sites/${remoteSiteId}/alerts/fix/`;
    const response = await wpComRestClient.postV2(path, form);
    if (response.code < 200 || response.code >= 300) {
      return false;
    }
    try {
      const json = JSON.parse(response.body) as Record<string, Object>;
      return json['ok'] === true;
    } catch (_e) {
      return false;
    }
  }

  async fixSingleThreat(remoteSiteId: number, threatId: number): Promise<boolean> {
    return await this.fixThreats(remoteSiteId, [threatId]);
  }

  async ignoreThreat(remoteSiteId: number, threatId: number): Promise<boolean> {
    const path = `sites/${remoteSiteId}/alerts/${threatId}`;
    const ignoreBody: IgnoreThreatBody = { ignore: 'true' };
    const response = await wpComRestClient.postV2(path, ignoreBody);
    return response.code >= 200 && response.code < 300;
  }

  async fetchScanHistory(remoteSiteId: number, localSiteId: number): Promise<ThreatRecord[]> {
    const path = `sites/${remoteSiteId}/scan/history/`;
    const response = await wpComRestClient.getV2(path);
    if (response.code < 200 || response.code >= 300) {
      throw new Error('history_failed');
    }
    try {
      const json = JSON.parse(response.body) as Record<string, Object>;
      const threatsRaw = json['threats'] as Array<Record<string, Object>> | undefined;
      const out: ThreatRecord[] = [];
      if (threatsRaw === undefined) {
        return out;
      }
      for (let i = 0; i < threatsRaw.length; i++) {
        const parsed = parseThreat(threatsRaw[i], localSiteId, remoteSiteId);
        if (parsed === undefined) {
          throw new Error('invalid_threat');
        }
        const status = parsed.status.toLowerCase();
        if (status === 'fixed' || status === 'ignored') {
          out.push(parsed);
        }
      }
      return out;
    } catch (e) {
      if (e instanceof Error && e.message === 'invalid_threat') {
        throw e;
      }
      throw new Error('history_failed');
    }
  }

  async fetchFixStatus(remoteSiteId: number, threatIds: number[]): Promise<Record<number, string> | undefined> {
    const query: Record<string, string> = {};
    for (let i = 0; i < threatIds.length; i++) {
      query[`threat_ids[${i}]`] = String(threatIds[i]);
    }
    const path = `sites/${remoteSiteId}/alerts/fix/`;
    const response = await wpComRestClient.getV2(path, query);
    if (response.code < 200 || response.code >= 300) {
      return undefined;
    }
    try {
      const json = JSON.parse(response.body) as Record<string, Object>;
      if (json['ok'] !== true) {
        return undefined;
      }
      const statuses: Record<number, string> = {};
      const keys = Object.keys(json);
      for (let i = 0; i < keys.length; i++) {
        const key = keys[i];
        if (key.startsWith('threat_') || key === 'threats') {
          const arr = json[key] as Array<Record<string, Object>> | undefined;
          if (arr !== undefined) {
            for (let j = 0; j < arr.length; j++) {
              const tid = Number(arr[j]['id'] ?? 0);
              const st = String(arr[j]['status'] ?? '');
              if (tid > 0 && st.length > 0) {
                statuses[tid] = st;
              }
            }
          }
        }
      }
      return statuses;
    } catch (_e) {
      return undefined;
    }
  }
}

export const scanRestService: ScanRestService = new ScanRestService();