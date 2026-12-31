import { appPreferencesStore } from '../persistence/AppPreferencesStore';

const PREF_EXPERIMENTAL_BLOCK_EDITOR: string = 'EXPERIMENTAL_FEATURE_CONFIGexperimental_block_editor';
const PREF_SITE_OVERRIDE_PREFIX: string = 'gutenberg_kit_site_override_';

export interface GutenbergKitFeatureState {
  isExperimentalBlockEditorEnabled: boolean;
  siteOverride: boolean | null;
}

export class GutenbergKitFeatureChecker {
  static async getFeatureState(siteUrl: string | undefined): Promise<GutenbergKitFeatureState> {
    const experimental =
      (await appPreferencesStore.getNumber(PREF_EXPERIMENTAL_BLOCK_EDITOR, 0)) === 1;
    let siteOverride: boolean | null = null;
    if (siteUrl !== undefined && siteUrl.length > 0) {
      const raw = await appPreferencesStore.getNumber(PREF_SITE_OVERRIDE_PREFIX + siteUrl, -1);
      if (raw === 0) {
        siteOverride = false;
      } else if (raw === 1) {
        siteOverride = true;
      }
    }
    return { isExperimentalBlockEditorEnabled: experimental, siteOverride };
  }

  static isGutenbergKitEnabled(state: GutenbergKitFeatureState): boolean {
    if (state.siteOverride !== null) {
      return state.siteOverride;
    }
    return state.isExperimentalBlockEditorEnabled;
  }
}