import { common } from '@kit.AbilityKit';
import { appPreferencesStore } from './AppPreferencesStore';
import { AccountSessionStore } from './AccountSessionStore';
import { wordPressRdbStore } from './WordPressRdbStore';
import { readerRdbStore } from './ReaderRdbStore';
import { SiteContextStore } from './SiteContextStore';
import { WpUserAgent } from '../connectivity/WpUserAgent';
import { AppLog } from '../support/logging/AppLog';
import { AppLogTag } from '../support/logging/AppLogTag';

const MAX_LOG_COUNT = 5;

export class WordPressBootstrap {
  private static initialized: boolean = false;

  static async initialize(context: common.Context, appName: string = 'WordPress', versionName: string = '1.0.0'): Promise<void> {
    if (WordPressBootstrap.initialized) {
      return;
    }
    WpUserAgent.configure(appName, versionName);
    await appPreferencesStore.attach(context);
    await AccountSessionStore.hydrate();
    await SiteContextStore.hydrate();
    await wordPressRdbStore.attach(context);
    await readerRdbStore.attach(context);
    // Site list + selected site are read after stores attach (WPMain / share intake).
    AppLog.enableRecording(true);
    try {
      await AppLog.enableLogFilePersistence(context, MAX_LOG_COUNT);
    } catch (_e) {
      AppLog.enableRecording(false);
      AppLog.e(AppLogTag.UTILS, 'Error enabling log file persistence');
    }
    AppLog.i(AppLogTag.UTILS, 'AppInitializer.init');
    WordPressBootstrap.initialized = true;
  }
}