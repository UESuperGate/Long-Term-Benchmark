import {
  experimentalFeaturesRepository,
  ExperimentalFeatureKey
} from '../../support/data/ExperimentalFeaturesRepository';
import { appPreferencesStore } from '../../persistence/AppPreferencesStore';

const KEY_SEND_USAGE: string = 'wp_pref_send_usage_stats';

@ObservedV2
export class ExperimentalFeaturesPageViewModel {
  @Trace editor: boolean = false;
  @Trace support: boolean = false;
  @Trace network: boolean = false;
  @Trace postTypes: boolean = false;
  @Trace debugBuild: boolean = false;
  @Trace trackingEnabled: boolean = false;
  @Trace showError: boolean = false;
  @Trace showFeedback: boolean = false;

  async start(debugBuild: boolean): Promise<void> {
    this.debugBuild = debugBuild;
    this.editor = await experimentalFeaturesRepository.readFeature('experimental_block_editor');
    this.support = await experimentalFeaturesRepository.readFeature('modern_support');
    this.network = await experimentalFeaturesRepository.readFeature('network_debugging');
    this.postTypes = false;
    this.trackingEnabled = await experimentalFeaturesRepository.isTrackNetworkEnabled();
  }

  value(id: number): boolean {
    if (id === 0) return this.editor;
    if (id === 1) return this.support;
    if (id === 2) return this.network;
    return this.postTypes;
  }

  async change(id: number, enabled: boolean): Promise<void> {
    const key = ExperimentalFeaturesPageViewModel.keyFor(id);
    if (key === undefined) {
      return;
    }
    if (key === 'experimental_block_editor' && !enabled) {
      this.editor = false;
      await experimentalFeaturesRepository.writeFeature(key, false);
      this.showFeedback = true;
      return;
    }
    if (key === 'network_debugging' && !enabled && this.trackingEnabled) {
      this.showError = true;
      return;
    }
    this.applyLocal(id, enabled);
    await experimentalFeaturesRepository.writeFeature(key, enabled);
    const optedOut = await appPreferencesStore.getBoolean(KEY_SEND_USAGE, true) === false;
    if (!optedOut) {
      // Analytics queue only; upload is async elsewhere.
    }
  }

  async toggleRow(id: number): Promise<void> {
    await this.change(id, !this.value(id));
  }

  dismissFeedback(): void { this.showFeedback = false; }
  dismissError(): void { this.showError = false; }

  feedbackPrefix(): string { return 'Editor'; }

  private applyLocal(id: number, enabled: boolean): void {
    if (id === 0) this.editor = enabled;
    else if (id === 1) this.support = enabled;
    else if (id === 2) this.network = enabled;
    else this.postTypes = enabled;
  }

  private static keyFor(id: number): ExperimentalFeatureKey | undefined {
    if (id === 0) return 'experimental_block_editor';
    if (id === 1) return 'modern_support';
    if (id === 2) return 'network_debugging';
    return undefined;
  }
}