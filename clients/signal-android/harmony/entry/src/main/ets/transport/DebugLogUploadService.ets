import { AppDependencies } from '../account/AppDependencies';
import { Success } from './NetworkResult';

const DEBUG_LOGS_UPLOAD_URL = 'https://debuglogs.org:443/';
const DEBUG_LOGS_PUBLIC_PREFIX = 'https://debuglogs.org/';

export interface DebugLogUploadSlot {
  postUrl: string;
  fields: Record<string, string>;
  publicUrl: string;
}

export class DebugLogUploadService {
  static async fetchUploadSlot(): Promise<DebugLogUploadSlot | undefined> {
    const client = AppDependencies.getSignalServiceNetworkAccess().getHttpClient();
    const textResult = await client.getText(DEBUG_LOGS_UPLOAD_URL);
    if (!(textResult instanceof Success)) {
      return undefined;
    }
    try {
      const json = JSON.parse(textResult.result) as { url?: string; fields?: Record<string, string> };
      if (!json.url || !json.fields || !json.fields.key) {
        return undefined;
      }
      return {
        postUrl: json.url,
        fields: json.fields,
        publicUrl: `${DEBUG_LOGS_PUBLIC_PREFIX}${json.fields.key}`,
      };
    } catch (_err) {
      return undefined;
    }
  }

  static async uploadGzip(slot: DebugLogUploadSlot, gzipBytes: ArrayBuffer): Promise<boolean> {
    const client = AppDependencies.getSignalServiceNetworkAccess().getHttpClient();
    const fields: Record<string, string> = { ...slot.fields, 'Content-Type': 'application/gzip' };
    const result = await client.postMultipart(slot.postUrl, fields, 'file', 'file', gzipBytes, 'application/gzip');
    return result instanceof Success;
  }
}