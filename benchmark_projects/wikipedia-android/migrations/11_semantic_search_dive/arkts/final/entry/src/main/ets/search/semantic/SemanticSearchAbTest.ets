import { WikipediaApp } from '../../WikipediaApp';
import { ABTest } from '../../analytics/ABTest';
import { Instrument, Task } from '../../sdk/Sdk';
import { Prefs } from '../../settings/Prefs';
import { RemoteConfig } from '../../settings/RemoteConfig';

export class SemanticSearchAbTest extends ABTest {
  constructor() {
    super('semantic-search-phase-2', ABTest.GROUP_SIZE_2);
  }

  getGroupName(): string {
    return this.group() === ABTest.GROUP_2 ? 'treatment' : 'control';
  }

  private isTestActive(): boolean {
    if (Prefs.semanticSearchIsTestActive()) {
      return true;
    }
    const androidv1 = RemoteConfig.config().androidv1;
    return androidv1 !== null && androidv1.semanticSearchEnabledv2 === true;
  }

  private isTestGroupUser(): boolean {
    return this.group() !== ABTest.GROUP_1;
  }

  private supportedLanguages(): string[] {
    const androidv1 = RemoteConfig.config().androidv1;
    if (androidv1 !== null && androidv1.semanticSearchLanguagesv2 !== null) {
      return androidv1.semanticSearchLanguagesv2;
    }
    return [];
  }

  private isLanguageSupported(languageCode: string | null): boolean {
    if (Prefs.semanticSearchLanguageOverride()) {
      return true;
    }
    if (languageCode === null) {
      return false;
    }
    const lower = languageCode.toLowerCase();
    const langs = this.supportedLanguages();
    for (let i = 0; i < langs.length; i++) {
      if (langs[i].toLowerCase() === lower) {
        return true;
      }
    }
    return false;
  }

  isSemanticSearchSettingVisible(): boolean {
    return this.isTestActive() && this.isTestGroupUser();
  }

  isSemanticSearchEligible(languageCode: string | null): boolean {
    return this.isTestActive() && this.isLanguageSupported(languageCode);
  }

  isSemanticSearchEnabled(languageCode: string | null): boolean {
    return this.isSemanticSearchEligible(languageCode) && this.isTestGroupUser() && Prefs.isSemanticSearchEnabled();
  }

  runIfEligible(fn: Task): void {
    const langs = WikipediaApp.instance().languageState.appLanguageCodes;
    for (let i = 0; i < langs.length; i++) {
      if (this.isSemanticSearchEligible(langs[i])) {
        fn();
        return;
      }
    }
  }

  setExperimentIfEligible(instrument: Instrument): void {
    this.runIfEligible(() => {
      instrument.setExperiment(this.name, this.getGroupName());
    });
  }
}
