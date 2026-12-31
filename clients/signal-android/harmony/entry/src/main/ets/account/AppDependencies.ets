import type { Context } from '@kit.AbilityKit';
import bundleManager from '@ohos.bundle.bundleManager';
import { RecipientCache } from '../contacts/RecipientCache';
import { DatabaseObserver } from '../persistence/DatabaseObserver';
import { SignalDatabase } from '../persistence/SignalDatabase';
import { DefaultSharedPreferences } from '../preferences/DefaultSharedPreferences';
import { SignalStore } from '../preferences/SignalStore';
import { ActiveCallRegistry } from '../calling/ActiveCallRegistry';
import { MainNavigationRepository } from '../messaging/main/MainNavigationRepository';
import { MainToolbarRepository } from '../messaging/main/MainToolbarRepository';
import { SignalServiceNetworkAccess } from '../transport/SignalServiceNetworkAccess';

export class AppDependencies {
  private static initialized: boolean = false;
  private static appVersion: string = '1.0.0';
  private static networkAccess: SignalServiceNetworkAccess | undefined;
  private static readonly databaseObserver: DatabaseObserver = new DatabaseObserver();
  private static readonly recipientCache: RecipientCache = new RecipientCache();
  private static readonly callRegistry: ActiveCallRegistry = new ActiveCallRegistry();

  static async init(context: Context): Promise<void> {
    if (AppDependencies.initialized) {
      return;
    }
    AppDependencies.appVersion = await AppDependencies.resolveAppVersion(context);
    await DefaultSharedPreferences.init(context);
    await SignalStore.init(context);
    await SignalDatabase.init(context);
    MainNavigationRepository.setObserver(AppDependencies.databaseObserver);
    MainToolbarRepository.setObserver(AppDependencies.databaseObserver);
    AppDependencies.networkAccess = new SignalServiceNetworkAccess(AppDependencies.appVersion);
    AppDependencies.initialized = true;
  }

  static isInitialized(): boolean {
    return AppDependencies.initialized;
  }

  static getSignalServiceNetworkAccess(): SignalServiceNetworkAccess {
    if (AppDependencies.networkAccess === undefined) {
      throw new Error('AppDependencies.init must be called first');
    }
    return AppDependencies.networkAccess;
  }

  static getDatabaseObserver(): DatabaseObserver {
    return AppDependencies.databaseObserver;
  }

  static getRecipientCache(): RecipientCache {
    return AppDependencies.recipientCache;
  }

  static getActiveCallRegistry(): ActiveCallRegistry {
    return AppDependencies.callRegistry;
  }

  static getAppVersion(): string {
    return AppDependencies.appVersion;
  }

  private static async resolveAppVersion(context: Context): Promise<string> {
    try {
      const flag = bundleManager.BundleFlag.GET_BUNDLE_INFO_WITH_APPLICATION;
      const info = await bundleManager.getBundleInfoForSelf(flag);
      if (info.versionName && info.versionName.length > 0) {
        return info.versionName;
      }
    } catch (_err) {
    }
    return context.applicationInfo?.versionName ?? '1.0.0';
  }
}