import { AccountInstance } from './AccountInstance';

export class BotPermissionsController {
  private readonly account: AccountInstance;
  locationGranted: Map<string, boolean> = new Map<string, boolean>();
  sensorsGranted: Map<string, boolean> = new Map<string, boolean>();
  activeSensorListeners: number = 0;

  constructor(account: AccountInstance) {
    this.account = account;
    const raw = this.account.storage.getString('bots', 'loc_grants');
    if (raw !== null && raw.length > 0) {
      const parts = raw.split(';');
      for (let i = 0; i < parts.length; i++) {
        const kv = parts[i].split('=');
        if (kv.length === 2) {
          this.locationGranted.set(kv[0], kv[1] === '1');
        }
      }
    }
  }

  grantPermissions(botId: string, location: boolean, sensors: boolean): void {
    this.locationGranted.set(botId, location);
    this.sensorsGranted.set(botId, sensors);
    this.activeSensorListeners = sensors ? 1 : 0;
    const pairs: string[] = [];
    this.locationGranted.forEach((v: boolean, k: string) => pairs.push(`${k}=${v ? '1' : '0'}`));
    this.account.storage.putString('bots', 'loc_grants', pairs.join(';'));
  }

  closeBotSession(): void {
    this.activeSensorListeners = 0;
  }
}
