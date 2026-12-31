@ObservedV2
export class StorySettingsPageViewModel {
  // TODO(data-layer): Populate these values from the story preferences and feature flags.
  @Trace storiesEnabled: boolean = true
  @Trace viewReceipts: boolean = true
  @Trace archiveAvailable: boolean = false
  @Trace archiveEnabled: boolean = false

  toggleReceipts(): void { this.viewReceipts = !this.viewReceipts }
  toggleArchive(): void { this.archiveEnabled = !this.archiveEnabled }
}
