import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';

const PREF_STORE_NAME: string = 'wordpress_app_prefs';

export class AppPreferencesStore {
  private pref?: preferences.Preferences;
  private context?: common.Context;

  async attach(context: common.Context): Promise<void> {
    this.context = context;
    this.pref = await preferences.getPreferences(context, PREF_STORE_NAME);
  }

  private ensureReady(): preferences.Preferences {
    if (this.pref === undefined) {
      throw new Error('AppPreferencesStore is not initialized');
    }
    return this.pref;
  }

  async getString(key: string, defaultValue: string = ''): Promise<string> {
    const pref = this.ensureReady();
    return await pref.get(key, defaultValue) as string;
  }

  async setString(key: string, value: string): Promise<void> {
    const pref = this.ensureReady();
    await pref.put(key, value);
    await pref.flush();
  }

  async getNumber(key: string, defaultValue: number = 0): Promise<number> {
    const pref = this.ensureReady();
    return await pref.get(key, defaultValue) as number;
  }

  async setNumber(key: string, value: number): Promise<void> {
    const pref = this.ensureReady();
    await pref.put(key, value);
    await pref.flush();
  }

  async getBoolean(key: string, defaultValue: boolean = false): Promise<boolean> {
    const pref = this.ensureReady();
    return await pref.get(key, defaultValue) as boolean;
  }

  async setBoolean(key: string, value: boolean): Promise<void> {
    const pref = this.ensureReady();
    await pref.put(key, value);
    await pref.flush();
  }

  async remove(key: string): Promise<void> {
    const pref = this.ensureReady();
    await pref.delete(key);
    await pref.flush();
  }
}

export const appPreferencesStore: AppPreferencesStore = new AppPreferencesStore();