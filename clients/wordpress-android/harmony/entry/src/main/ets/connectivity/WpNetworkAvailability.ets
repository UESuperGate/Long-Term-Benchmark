import { connection } from '@kit.NetworkKit';

export function isNetworkAvailable(): boolean {
  try {
    return connection.hasDefaultNetSync();
  } catch (_e) {
    return true;
  }
}