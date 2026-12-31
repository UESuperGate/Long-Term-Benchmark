import { cryptoFramework } from '@kit.CryptoArchitectureKit';
import { SignalStore } from '../preferences/SignalStore';

export class SvrPinService {
  static canDisablePin(): boolean {
    const store = SignalStore.get();
    return store.svr.hasPin && !store.svr.isRegistrationLockEnabled;
  }

  static async setPin(pin: string): Promise<void> {
    const hash = await SvrPinService.sha256(pin);
    const store = SignalStore.get();
    store.svr.setPinHash(hash);
    store.svr.setHasPin(true);
    store.svr.setHasOptedOut(false);
  }

  static validateWeakPin(pin: string, alphanumeric: boolean): boolean {
    const value = pin.trim();
    if (value.length < 4) {
      return false;
    }
    if (alphanumeric) {
      return true;
    }
    const digits = value.normalize('NFKC');
    if (!/^\d+$/.test(digits)) {
      return true;
    }
    let ascending = true;
    let descending = true;
    let repeated = true;
    for (let i = 1; i < digits.length; i++) {
      const diff = digits.charCodeAt(i) - digits.charCodeAt(i - 1);
      if (diff !== 1) {
        ascending = false;
      }
      if (diff !== -1) {
        descending = false;
      }
      if (diff !== 0) {
        repeated = false;
      }
    }
    return !(ascending || descending || repeated);
  }

  static optOut(): void {
    const store = SignalStore.get();
    store.svr.setHasOptedOut(true);
    store.svr.setHasPin(false);
    store.svr.setPinHash('');
  }

  private static async sha256(text: string): Promise<string> {
    const md = cryptoFramework.createMd('SHA256');
    await md.update({ data: new Uint8Array(new TextEncoder().encode(text)) });
    const out = await md.digest();
    return Array.from(out.data)
      .map((b) => b.toString(16).padStart(2, '0'))
      .join('');
  }
}