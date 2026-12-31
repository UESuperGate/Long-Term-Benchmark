import { connection } from '@kit.NetworkKit';

export class WpNetworkReachability {
  static async hasInternet(): Promise<boolean> {
    try {
      const netHandle = await connection.getDefaultNet();
      const props = await connection.getNetCapabilities(netHandle);
      return props !== undefined && props.networkCap !== undefined &&
        props.networkCap.includes(connection.NetCap.NET_CAPABILITY_INTERNET);
    } catch (_e) {
      return false;
    }
  }
}