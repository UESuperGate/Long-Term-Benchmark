export class DebugFeatureItem {
  constructor(public key: string, public value: boolean | null, public source: string) {}
}

export class DebugFieldItem {
  constructor(public key: string, public value: string, public source: string) {}
}

@ObservedV2
export class DebugSettingsPageViewModel {
  @Trace tab: number = 0;
  // TODO(data-layer): load generated remote defaults and current flag values from the feature configuration service.
  @Trace remoteFeatures: DebugFeatureItem[] = [
    new DebugFeatureItem('android_new_stats', false, 'Local value'),
    new DebugFeatureItem('blaze', false, 'Local value')
  ];
  // TODO(data-layer): obtain actual remote field values and their sources.
  @Trace fields: DebugFieldItem[] = [];
  // TODO(data-layer): load the generated complete FeaturesInDevelopment list and manual overrides.
  @Trace developmentFeatures: DebugFeatureItem[] = [
    new DebugFeatureItem('BetaSiteDesignsFeatureConfig', null, ''),
    new DebugFeatureItem('LandOnTheEditorFeatureConfig', null, '')
  ];

  toggle(key: string): void {
    // TODO(data-layer): persist a manual override and reload the selected tab.
    if (this.tab === 0) {
      this.remoteFeatures = this.remoteFeatures.map((item: DebugFeatureItem) => item.key === key ?
        new DebugFeatureItem(item.key, item.value === null ? true : !item.value, 'Manual') : item);
    } else if (this.tab === 2) {
      this.developmentFeatures = this.developmentFeatures.map((item: DebugFeatureItem) => item.key === key ?
        new DebugFeatureItem(item.key, item.value === null ? true : !item.value, '') : item);
    }
  }
}
