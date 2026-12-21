export class TelegramNotificationAdapter {
  mutedTopics: Set<string> = new Set<string>();

  setTopicMuted(key: string, muted: boolean): void {
    if (muted) {
      this.mutedTopics.add(key);
    } else {
      this.mutedTopics.delete(key);
    }
  }
}
