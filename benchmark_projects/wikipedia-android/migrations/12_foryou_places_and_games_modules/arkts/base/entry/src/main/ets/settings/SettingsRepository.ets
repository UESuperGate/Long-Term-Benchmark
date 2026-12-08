import { Cancellable, PrefsIo } from '../sdk/Sdk';
import { WikipediaApp } from '../WikipediaApp';

export type StringSetListener = (items: string[]) => void;

export class SettingsRepository {
  private static readonly HIDDEN_MODULES_KEY: string = 'hiddenModules';

  private static io(): PrefsIo {
    return WikipediaApp.getInstance().prefsIo;
  }

  static currentHiddenModules(): string[] {
    return SettingsRepository.io().getStringSet(SettingsRepository.HIDDEN_MODULES_KEY, []);
  }

  static addHiddenModule(moduleKey: string): void {
    const current = SettingsRepository.currentHiddenModules();
    if (current.indexOf(moduleKey) < 0) {
      current.push(moduleKey);
      SettingsRepository.io().setStringSet(SettingsRepository.HIDDEN_MODULES_KEY, current);
    }
  }

  static removeHiddenModule(moduleKey: string): void {
    const filtered = SettingsRepository.currentHiddenModules().filter((item: string) => item !== moduleKey);
    SettingsRepository.io().setStringSet(SettingsRepository.HIDDEN_MODULES_KEY, filtered);
  }

  static observeHiddenModules(listener: StringSetListener): Cancellable {
    listener(SettingsRepository.currentHiddenModules());
    return SettingsRepository.io().observeKeys([SettingsRepository.HIDDEN_MODULES_KEY], () => {
      listener(SettingsRepository.currentHiddenModules());
    });
  }
}
