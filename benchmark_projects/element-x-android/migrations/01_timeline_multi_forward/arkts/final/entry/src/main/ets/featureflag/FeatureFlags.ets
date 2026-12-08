/*
 * ArkTS port of libraries/featureflag/api (Element X Android v26.10.1), reduced to the flags this screen reads.
 */
export enum FeatureFlags {
  NewTimelineEventRenderer = 'NewTimelineEventRenderer',
  MessageMultiSelect = 'MessageMultiSelect'
}

export function featureFlagDefault(flag: FeatureFlags): boolean {
  switch (flag) {
    case FeatureFlags.NewTimelineEventRenderer:
      return false;
    default:
      return false;
  }
}

export type FeatureFlagListener = (enabled: boolean) => void;

export interface FeatureFlagService {
  isFeatureEnabled(flag: FeatureFlags): boolean;

  /** Registers [listener], called with the current value and then whenever [flag] changes. */
  observe(flag: FeatureFlags, listener: FeatureFlagListener): void;
}
