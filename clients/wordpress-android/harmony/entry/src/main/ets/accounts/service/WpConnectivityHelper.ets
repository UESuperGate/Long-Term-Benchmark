import { connection } from '@kit.NetworkKit';

export class WpConnectivityHelper {
  static hasDefaultNetwork(): boolean {
    const netHandle = connection.getDefaultNetSync();
    return netHandle !== undefined && netHandle.netId >= 0;
  }
}