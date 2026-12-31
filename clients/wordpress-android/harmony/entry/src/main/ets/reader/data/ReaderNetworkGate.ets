import { WpNetworkMonitor } from '../../connectivity/WpNetworkMonitor';

export class ReaderNetworkGate {
  private static cached: boolean = true;

  static async refresh(): Promise<boolean> {
    ReaderNetworkGate.cached = await WpNetworkMonitor.isNetworkAvailable();
    return ReaderNetworkGate.cached;
  }

  static isAvailableSync(): boolean {
    return ReaderNetworkGate.cached;
  }
}