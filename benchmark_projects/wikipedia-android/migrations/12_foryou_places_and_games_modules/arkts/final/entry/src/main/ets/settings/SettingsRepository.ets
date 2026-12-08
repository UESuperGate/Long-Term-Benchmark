import { Cancellable, PrefsIo } from '../sdk/Sdk';
import { WikipediaApp } from '../WikipediaApp';
import { Prefs } from './Prefs';

export type StringSetListener = (items: string[]) => void;

export class SettingsRepository {
  private static readonly MAX_HIDDEN_CARDS: number = 100;
  private static readonly HIDDEN_MODULES_KEY: string = 'hiddenModules';
  private static readonly HIDDEN_CARDS_KEY: string = 'hiddenCards';

  private static io(): PrefsIo {
    return WikipediaApp.getInstance().prefsIo;
  }

  static currentHiddenModules(): string[] {
    return SettingsRepository.io().getStringSet(SettingsRepository.HIDDEN_MODULES_KEY, []);
  }

  static currentHiddenCards(): string[] {
    return SettingsRepository.io().getStringSet(SettingsRepository.HIDDEN_CARDS_KEY, []);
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

  static addHiddenCard(cardKey: string): void {
    let current = SettingsRepository.currentHiddenCards();
    if (current.indexOf(cardKey) >= 0) {
      return;
    }
    if (current.length >= SettingsRepository.MAX_HIDDEN_CARDS) {
      current = current.slice(1);
    }
    current.push(cardKey);
    SettingsRepository.io().setStringSet(SettingsRepository.HIDDEN_CARDS_KEY, current);
  }

  static removeHiddenCard(cardKey: string): void {
    const filtered = SettingsRepository.currentHiddenCards().filter((item: string) => item !== cardKey);
    SettingsRepository.io().setStringSet(SettingsRepository.HIDDEN_CARDS_KEY, filtered);
  }

  static observeHiddenCards(listener: StringSetListener): Cancellable {
    listener(SettingsRepository.currentHiddenCards());
    return SettingsRepository.io().observeKeys([SettingsRepository.HIDDEN_CARDS_KEY], () => {
      listener(SettingsRepository.currentHiddenCards());
    });
  }

  static migrateLegacyHiddenCards(): void {
    const legacy = Prefs.getHiddenCards();
    if (legacy.length === 0) {
      return;
    }
    const merged = SettingsRepository.currentHiddenCards().slice();
    for (let i = 0; i < legacy.length; i++) {
      if (merged.indexOf(legacy[i]) < 0) {
        merged.push(legacy[i]);
      }
    }
    const start = Math.max(0, merged.length - SettingsRepository.MAX_HIDDEN_CARDS);
    SettingsRepository.io().setStringSet(SettingsRepository.HIDDEN_CARDS_KEY, merged.slice(start));
    Prefs.setHiddenCards([]);
  }
}
