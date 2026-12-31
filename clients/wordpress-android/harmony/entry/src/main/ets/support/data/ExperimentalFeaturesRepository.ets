import { appPreferencesStore } from '../../persistence/AppPreferencesStore';

const PREFIX: string = 'EXPERIMENTAL_FEATURE_CONFIG';
const KEY_TRACK_NETWORK: string = 'IS_TRACK_NETWORK_REQUESTS_ENABLED';

export type ExperimentalFeatureKey = 'experimental_block_editor' | 'modern_support' | 'network_debugging';

export class ExperimentalFeaturesRepository {
  async readFeature(key: ExperimentalFeatureKey): Promise<boolean> {
    return await appPreferencesStore.getBoolean(PREFIX + key, false);
  }

  async writeFeature(key: ExperimentalFeatureKey, enabled: boolean): Promise<void> {
    await appPreferencesStore.setBoolean(PREFIX + key, enabled);
  }

  async isTrackNetworkEnabled(): Promise<boolean> {
    return await appPreferencesStore.getBoolean(KEY_TRACK_NETWORK, false);
  }
}

export const experimentalFeaturesRepository: ExperimentalFeaturesRepository = new ExperimentalFeaturesRepository();