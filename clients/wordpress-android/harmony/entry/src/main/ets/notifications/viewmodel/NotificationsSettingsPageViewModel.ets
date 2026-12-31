import { notificationsSettingsRepository } from '../model/NotificationsSettingsRepository';
import { AccountSessionStore } from '../../persistence/AccountSessionStore';

@ObservedV2
export class NotificationsSettingsPageViewModel {
  @Trace enabled: boolean = true;
  @Trace message: string = '';
  @Trace signedIn: boolean = true;

  async load(): Promise<void> {
    this.signedIn = AccountSessionStore.isSignedIn();
    if (!this.signedIn) {
      this.message = 'redirect_launch';
      return;
    }
    await notificationsSettingsRepository.refreshRemoteSettings();
    this.enabled = await notificationsSettingsRepository.loadMasterEnabled();
    this.message = '';
  }

  async setEnabled(value: boolean): Promise<void> {
    this.enabled = value;
    await notificationsSettingsRepository.saveMasterEnabled(value);
  }
}