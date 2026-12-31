import { connection } from '@kit.NetworkKit';

/** Mirrors NetworkUtilsWrapper.isNetworkAvailable() for REST gating. */
export class WpNetworkMonitor {
  static async isNetworkAvailable(): Promise<boolean> {
    try {
      const net = await connection.getDefaultNet();
      const caps = await connection.getNetCapabilities(net);
      if (caps === undefined) {
        return false;
      }
      return caps.networkCap !== undefined;
    } catch (_e) {
      return false;
    }
  }
}