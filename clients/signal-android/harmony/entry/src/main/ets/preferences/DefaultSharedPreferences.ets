import { preferences } from '@kit.ArkData';
import type { Context } from '@kit.AbilityKit';

const STORE_NAME = 'defaultSharedPreferences';

export class DefaultSharedPreferences {
  private static prefs: preferences.Preferences | undefined;

  static async init(context: Context): Promise<void> {
    if (DefaultSharedPreferences.prefs !== undefined) {
      return;
    }
    DefaultSharedPreferences.prefs = await preferences.getPreferences(context, STORE_NAME);
  }

  private static store(): preferences.Preferences {
    if (DefaultSharedPreferences.prefs === undefined) {
      throw new Error('DefaultSharedPreferences not initialized');
    }
    return DefaultSharedPreferences.prefs;
  }

  static getBoolean(key: string, defaultValue: boolean): boolean {
    return DefaultSharedPreferences.store().getSync(key, defaultValue) as boolean;
  }

  static getString(key: string, defaultValue: string): string {
    return DefaultSharedPreferences.store().getSync(key, defaultValue) as string;
  }

  static getInt(key: string, defaultValue: number): number {
    return DefaultSharedPreferences.store().getSync(key, defaultValue) as number;
  }

  static putBoolean(key: string, value: boolean): void {
    DefaultSharedPreferences.store().putSync(key, value);
    void DefaultSharedPreferences.store().flush();
  }

  static putString(key: string, value: string): void {
    DefaultSharedPreferences.store().putSync(key, value);
    void DefaultSharedPreferences.store().flush();
  }

  static getInt(key: string, defaultValue: number): number {
    return DefaultSharedPreferences.store().getSync(key, defaultValue) as number;
  }

  static putInt(key: string, value: number): void {
    DefaultSharedPreferences.store().putSync(key, value);
    void DefaultSharedPreferences.store().flush();
  }

  static isPassphraseInitialized(): boolean {
    return DefaultSharedPreferences.getBoolean('passphrase_initialized', false);
  }

  static setPassphraseInitialized(initialized: boolean): void {
    DefaultSharedPreferences.putBoolean('passphrase_initialized', initialized);
  }
}