import connection from '@ohos.net.connection';
import { ConnectionStateProbe } from '../core/Connectivity';

// The omitted net specifier subscribes to changes of the default network.
// The system owns delivery; no polling timer or synthetic availability events.
export class ConnectivityProbe implements ConnectionStateProbe {
  private listener: connection.NetConnection | null = null;
  isInternetAvailable(): boolean {
    if (!connection.hasDefaultNetSync()) return false;
    const capabilities = connection.getNetCapabilitiesSync(connection.getDefaultNetSync());
    return capabilities.networkCap?.includes(connection.NetCap.NET_CAPABILITY_INTERNET) || false;
  }
  registerNetworkListener(onAvailable: () => void, onLost: () => void): Promise<void> {
    if (this.listener) return Promise.resolve();
    const listener = connection.createNetConnection();
    listener.on('netAvailable', () => { if (this.listener === listener) onAvailable(); });
    listener.on('netLost', () => { if (this.listener === listener) onLost(); });
    this.listener = listener;
    return new Promise<void>((resolve, reject) => {
      try {
        listener.register((error) => {
          if (error) { this.listener = null; reject(new Error('Network observation registration unavailable')); }
          else resolve();
        });
      } catch (error) { this.listener = null; reject(error as Error); }
    });
  }
}
