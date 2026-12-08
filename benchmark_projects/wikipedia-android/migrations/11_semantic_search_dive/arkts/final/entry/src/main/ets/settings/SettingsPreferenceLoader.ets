import { TestKitchenAdapter } from '../analytics/testkitchen/TestKitchenAdapter';
import { SemanticSearchAbTest } from '../search/semantic/SemanticSearchAbTest';
import { Preference, PreferencesXml } from './Preference';
import { PreferenceKeys, Prefs } from './Prefs';
import { SettingsFragment } from './SettingsFragment';

export class SettingsPreferenceLoader {
  private fragment: SettingsFragment;

  constructor(fragment: SettingsFragment) {
    this.fragment = fragment;
  }

  private findPreference(key: string): Preference {
    const pref = this.fragment.findPreference(key);
    if (pref === null) {
      throw new Error(`Missing preference: ${key}`);
    }
    return pref;
  }

  loadPreferences(): void {
    this.fragment.preferences = PreferencesXml.inflate();
    this.updateSemanticSearchPreference();
  }

  updateSemanticSearchPreference(): void {
    const semanticSearchPref = this.findPreference(PreferenceKeys.SEMANTIC_SEARCH_SETTINGS_CATEGORY);
    semanticSearchPref.isVisible = new SemanticSearchAbTest().isSemanticSearchSettingVisible();
    const enabledPref = this.findPreference(PreferenceKeys.SEMANTIC_SEARCH_ENABLED);
    enabledPref.isVisible = semanticSearchPref.isVisible;
    enabledPref.isChecked = Prefs.isSemanticSearchEnabled();
    enabledPref.onPreferenceChangeListener = (pref: Preference, newValue: Object): boolean => {
      const isEnable = newValue === true;
      const semanticSearchAbTest = new SemanticSearchAbTest();
      semanticSearchAbTest.runIfEligible(() => {
        const inst = TestKitchenAdapter.client().getInstrument('apps-search')
          .setExperiment(semanticSearchAbTest.name, semanticSearchAbTest.getGroupName());
        inst.submitInteraction(
          isEnable ? 'enable' : 'disable',
          'settings',
          'semantic_search'
        );
      });
      return true;
    };
  }
}
