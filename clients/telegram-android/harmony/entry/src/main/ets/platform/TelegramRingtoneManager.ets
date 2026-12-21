export class TelegramRingtoneManager {
  activeRingtoneId: string = 'default';

  select(id: string): void {
    this.activeRingtoneId = id;
  }
}
