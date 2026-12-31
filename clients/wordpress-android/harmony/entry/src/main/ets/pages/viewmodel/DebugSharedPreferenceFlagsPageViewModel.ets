export class DebugPreferenceFlag {
  key: string;
  value: boolean;

  constructor(key: string, value: boolean) {
    this.key = key;
    this.value = value;
  }
}

@ObservedV2
export class DebugSharedPreferenceFlagsPageViewModel {
  // TODO(data-layer): load all boolean preferences and overlay explicit debug preferences.
  @Trace flags: DebugPreferenceFlag[] = [new DebugPreferenceFlag('prefs_always_show_announcement', false)];

  setFlag(key: string, value: boolean): void {
    // TODO(data-layer): persist the changed value with the preferences repository.
    this.flags = this.flags.map((flag: DebugPreferenceFlag) =>
      flag.key === key ? new DebugPreferenceFlag(flag.key, value) : flag);
  }
}
