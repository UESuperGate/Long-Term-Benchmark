import { WikipediaApp } from '../WikipediaApp';
import { Cancellable, Task } from '../sdk/Sdk';

export class PrefsIoUtil {
  static getInt(key: string, defaultValue: number): number {
    return WikipediaApp.instance().prefsIo.getInt(key, defaultValue);
  }

  static setInt(key: string, value: number): void {
    WikipediaApp.instance().prefsIo.setInt(key, value);
  }

  static getBoolean(key: string, defaultValue: boolean): boolean {
    return WikipediaApp.instance().prefsIo.getBoolean(key, defaultValue);
  }

  static setBoolean(key: string, value: boolean): void {
    WikipediaApp.instance().prefsIo.setBoolean(key, value);
  }

  static getString(key: string, defaultValue: string | null): string | null {
    return WikipediaApp.instance().prefsIo.getString(key, defaultValue);
  }

  static setString(key: string, value: string | null): void {
    WikipediaApp.instance().prefsIo.setString(key, value);
  }
}

export class PreferenceKeys {
  static readonly SYNC_READING_LISTS: string = 'syncReadingLists';
}

export class Prefs {
  static appInstallId(): string {
    return WikipediaApp.instance().appInstallID;
  }

  static observeKeys(keys: string[], listener: Task): Cancellable {
    return WikipediaApp.instance().prefsIo.observeKeys(keys, listener);
  }
}
