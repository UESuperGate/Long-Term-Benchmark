import { cryptoFramework } from '@kit.CryptoArchitectureKit';
import { DefaultSharedPreferences } from '../preferences/DefaultSharedPreferences';
import { KeyCacheLock } from './KeyCacheLock';
import { SignalStore } from '../preferences/SignalStore';

const PASSPHRASE_HASH_KEY = 'passphrase_sha256';

export class PassphraseAuthenticator {
  static screenLockEnabled(): boolean {
    return DefaultSharedPreferences.getBoolean('screen_lock_enabled', false);
  }

  static setScreenLockEnabled(enabled: boolean): void {
    DefaultSharedPreferences.putBoolean('screen_lock_enabled', enabled);
  }

  static async registerPassphrase(passphrase: string): Promise<void> {
    const hash = await PassphraseAuthenticator.sha256Hex(passphrase);
    DefaultSharedPreferences.putString(PASSPHRASE_HASH_KEY, hash);
    DefaultSharedPreferences.setPassphraseInitialized(true);
    KeyCacheLock.setLocked(false);
  }

  static async verifyPassphrase(passphrase: string): Promise<boolean> {
    const expected = DefaultSharedPreferences.getString(PASSPHRASE_HASH_KEY, '');
    if (expected.length === 0) {
      await PassphraseAuthenticator.registerPassphrase(passphrase);
      return true;
    }
    const actual = await PassphraseAuthenticator.sha256Hex(passphrase);
    if (actual === expected) {
      KeyCacheLock.setLocked(false);
      return true;
    }
    return false;
  }

  static passphraseDisabled(): boolean {
    return SignalStore.get().settings.passphraseDisabled;
  }

  private static async sha256Hex(text: string): Promise<string> {
    const md = cryptoFramework.createMd('SHA256');
    await md.update({ data: new Uint8Array(new TextEncoder().encode(text)) });
    const out = await md.digest();
    return Array.from(out.data)
      .map((b) => b.toString(16).padStart(2, '0'))
      .join('');
  }
}