import { DefaultSharedPreferences } from '../preferences/DefaultSharedPreferences';
import { SignalDatabase } from '../persistence/SignalDatabase';

const APP_MIGRATION_VERSION_KEY = 'pref_app_migration_version';
export const APPLICATION_MIGRATION_CURRENT_VERSION = 330;

type MigrationListener = (running: boolean | undefined) => void;

export class ApplicationMigrations {
  private static uiBlocking: boolean | undefined = undefined;
  private static listeners: MigrationListener[] = [];

  static subscribe(listener: MigrationListener): () => void {
    ApplicationMigrations.listeners.push(listener);
    listener(ApplicationMigrations.uiBlocking);
    return () => {
      ApplicationMigrations.listeners = ApplicationMigrations.listeners.filter((l) => l !== listener);
    };
  }

  private static notify(): void {
    for (const listener of ApplicationMigrations.listeners) {
      listener(ApplicationMigrations.uiBlocking);
    }
  }

  static getAppMigrationVersion(): number {
    return DefaultSharedPreferences.getInt(APP_MIGRATION_VERSION_KEY, 1);
  }

  static setAppMigrationVersion(version: number): void {
    DefaultSharedPreferences.putInt(APP_MIGRATION_VERSION_KEY, version);
  }

  static isUiBlockingMigrationRunning(): boolean {
    return ApplicationMigrations.uiBlocking === true;
  }

  static async runPendingMigrationsIfNeeded(): Promise<void> {
    const lastSeen = ApplicationMigrations.getAppMigrationVersion();
    if (lastSeen >= APPLICATION_MIGRATION_CURRENT_VERSION) {
      ApplicationMigrations.uiBlocking = false;
      ApplicationMigrations.notify();
      return;
    }
    ApplicationMigrations.uiBlocking = true;
    ApplicationMigrations.notify();
    await SignalDatabase.get();
    ApplicationMigrations.setAppMigrationVersion(APPLICATION_MIGRATION_CURRENT_VERSION);
    ApplicationMigrations.uiBlocking = false;
    ApplicationMigrations.notify();
  }
}