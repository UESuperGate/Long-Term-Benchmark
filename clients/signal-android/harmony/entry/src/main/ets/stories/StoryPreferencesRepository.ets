import { SignalStore } from '../preferences/SignalStore';

export class StoryPreferencesRepository {
  static loadState(): {
    storiesEnabled: boolean;
    viewReceipts: boolean;
    archiveAvailable: boolean;
    archiveEnabled: boolean;
  } {
    const settings = SignalStore.get().settings;
    const labs = SignalStore.get().labs;
    return {
      storiesEnabled: settings.storiesEnabled,
      viewReceipts: settings.storyViewReceipts,
      archiveAvailable: labs.storyArchive,
      archiveEnabled: settings.storyArchiveEnabled,
    };
  }

  static setStoriesEnabled(enabled: boolean): void {
    SignalStore.get().settings.storiesEnabled = enabled;
  }

  static setViewReceipts(enabled: boolean): void {
    SignalStore.get().settings.storyViewReceipts = enabled;
  }

  static setArchiveEnabled(enabled: boolean): void {
    SignalStore.get().settings.storyArchiveEnabled = enabled;
  }
}