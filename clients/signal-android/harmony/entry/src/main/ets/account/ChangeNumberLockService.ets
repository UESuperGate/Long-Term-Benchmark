import { AppDependencies } from './AppDependencies';
import { Success } from '../transport/NetworkResult';
import { SignalStore } from '../preferences/SignalStore';
import {
  parsePendingChangeNumberMetadata,
  PendingChangeNumberMetadata,
  serializePendingChangeNumberMetadata,
} from './PendingChangeNumberMetadata';

export type ChangeNumberLockOutcome =
  | { kind: 'missing_metadata' }
  | { kind: 'confirmed'; e164: string }
  | { kind: 'unconfirmed'; errorType: string };

/**
 * ChangeNumberLockActivity.kt:68 / ChangeNumberViewModel.kt:184 — reattempt local change.
 */
export class ChangeNumberLockService {
  static loadMetadata(): PendingChangeNumberMetadata | undefined {
    const store = SignalStore.get();
    return parsePendingChangeNumberMetadata(store.misc.getPendingChangeNumberMetadataJson());
  }

  static async reattemptChange(): Promise<ChangeNumberLockOutcome> {
    const store = SignalStore.get();
    const metadata = ChangeNumberLockService.loadMetadata();
    if (metadata === undefined || metadata.newE164.length === 0) {
      return { kind: 'missing_metadata' };
    }

    try {
      const whoAmI = await ChangeNumberLockService.fetchWhoAmI();
      const remoteE164 = whoAmI.number;
      const localE164 = store.account.e164;

      const remoteMatchesPrevious = remoteE164 === metadata.previousE164;
      const remoteMatchesNew = remoteE164 === metadata.newE164;
      const remoteMatchesLocal = remoteE164 === localE164;

      let reattempt = false;
      if (remoteMatchesLocal && remoteMatchesPrevious) {
        reattempt = false;
      } else if (remoteMatchesNew) {
        reattempt = true;
      } else {
        return { kind: 'unconfirmed', errorType: 'IllegalStateException' };
      }

      if (reattempt && remoteE164.length > 0) {
        store.account.e164 = remoteE164;
      }

      store.misc.unlockChangeNumber();
      store.misc.clearPendingChangeNumberMetadata();
      return { kind: 'confirmed', e164: store.account.e164 };
    } catch (err) {
      const errorType = err instanceof Error ? err.constructor.name : 'IOException';
      return { kind: 'unconfirmed', errorType };
    }
  }

  static applyConfirmedLocal(metadata: PendingChangeNumberMetadata): void {
    const store = SignalStore.get();
    store.account.e164 = metadata.newE164;
    store.misc.unlockChangeNumber();
    store.misc.clearPendingChangeNumberMetadata();
  }

  static unlockWithoutMetadata(): void {
    const store = SignalStore.get();
    store.misc.unlockChangeNumber();
    store.misc.clearPendingChangeNumberMetadata();
    store.misc.schedulePostChangeNumberJobs();
  }

  private static async fetchWhoAmI(): Promise<{ number: string; pni: string }> {
    const http = AppDependencies.getSignalServiceNetworkAccess().getHttpClient();
    const url = 'https://chat.signal.org/v1/accounts/whoami';
    const result = await http.getText(url);
    if (!result.isSuccess()) {
      throw new Error('IOException');
    }
    const body = (result as Success<string>).result;
    const parsed = JSON.parse(body) as { number?: string; pni?: string };
    return {
      number: parsed.number ?? '',
      pni: parsed.pni ?? '',
    };
  }

  static persistMetadata(metadata: PendingChangeNumberMetadata): void {
    SignalStore.get().misc.setPendingChangeNumberMetadataJson(serializePendingChangeNumberMetadata(metadata));
  }
}