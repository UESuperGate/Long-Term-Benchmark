/** Mirrors StoryMutePolicy.kt — session mute until app backgrounds. */
export class StoryMutePolicy {
  private static contentMuted: boolean = true;
  private static userUnmutedThisSession: boolean = false;

  static isContentMuted(): boolean {
    if (StoryMutePolicy.userUnmutedThisSession) {
      return false;
    }
    return StoryMutePolicy.contentMuted;
  }

  static onVolumeUp(): void {
    StoryMutePolicy.userUnmutedThisSession = true;
    StoryMutePolicy.contentMuted = false;
  }

  static onAppBackgrounded(): void {
    StoryMutePolicy.userUnmutedThisSession = false;
    StoryMutePolicy.contentMuted = true;
  }

  static onRingerSilent(isSilent: boolean): void {
    if (isSilent) {
      StoryMutePolicy.contentMuted = true;
    }
  }
}