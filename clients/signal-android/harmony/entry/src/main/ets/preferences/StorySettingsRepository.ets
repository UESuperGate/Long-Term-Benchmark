import { SignalStore } from './SignalStore';

export class StorySettingsRepository {
  static load(): { storiesEnabled: boolean; viewReceipts: boolean; archiveAvailable: boolean; archiveEnabled: boolean } {
    const store = SignalStore.get();
    return {
      storiesEnabled: store.settings.storiesEnabled,
      viewReceipts: store.settings.storyViewReceipts,
      archiveAvailable: store.labs.storyArchive,
      archiveEnabled: store.settings.storyArchiveEnabled,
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

  static getArchiveDurationLabel(): string {
    const days = SignalStore.get().settings.storyArchiveDurationDays;
    return `${days} days`;
  }

  static cycleArchiveDuration(): void {
    const store = SignalStore.get();
    const current = store.settings.storyArchiveDurationDays;
    const next = current <= 7 ? 30 : current <= 30 ? 90 : 7;
    store.settings.storyArchiveDurationDays = next;
  }

  static turnOffStories(): void {
    SignalStore.get().settings.storiesEnabled = false;
  }
}