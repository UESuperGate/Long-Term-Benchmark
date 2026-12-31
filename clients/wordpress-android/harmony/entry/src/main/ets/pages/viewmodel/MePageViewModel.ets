import { AccountSessionStore } from '../../persistence/AccountSessionStore';
import { accountLocalStore } from '../../persistence/AccountLocalStore';
import { appPreferencesStore } from '../../persistence/AppPreferencesStore';

const KEY_QR_ENABLED: string = 'enable_qrcode_auth_flow';

@ObservedV2
export class MePageViewModel {
  @Trace loggedIn: boolean = false;
  @Trace displayName: string = '';
  @Trace username: string = '';
  @Trace showQr: boolean = false;
  @Trace showDomains: boolean = false;
  @Trace showRecommend: boolean = true;

  async refresh(): Promise<void> {
    this.loggedIn = AccountSessionStore.isSignedIn();
    const account = await accountLocalStore.load();
    this.displayName = account.displayName;
    this.username = account.userName;
    this.showQr = await appPreferencesStore.getBoolean(KEY_QR_ENABLED, false);
  }

  async disconnect(): Promise<void> {
    await AccountSessionStore.clearAccessToken();
    await accountLocalStore.clear();
    await this.refresh();
  }
}