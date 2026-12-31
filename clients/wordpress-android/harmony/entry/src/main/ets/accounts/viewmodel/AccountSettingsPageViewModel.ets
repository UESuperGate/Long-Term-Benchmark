import {
  accountSettingsRepository,
  AccountSettingsErrorKind,
  AccountSettingsRepository,
  AccountSettingsUpdatePayload
} from '../service/AccountSettingsRepository';
import { siteListStore } from '../../persistence/SiteListStore';
import { isValidAccountPassword, isValidEmail, isValidWebUrl } from '../service/InputValidators';
import { WpConnectivityHelper } from '../service/WpConnectivityHelper';

export enum AccountClosureDialogState {
  HIDDEN = 'hidden',
  CONFIRM = 'confirm',
  ATOMIC_ERROR = 'atomic_error',
  SUCCESS = 'success',
  ERROR = 'error',
  CLOSING = 'closing'
}

@ObservedV2
export class AccountSettingsPageViewModel {
  @Trace username: string = '';
  @Trace email: string = '';
  @Trace primarySite: string = '';
  @Trace primarySiteDetail: string = '';
  @Trace webAddress: string = '';
  @Trace usernameEnabled: boolean = false;
  @Trace emailEnabled: boolean = true;
  @Trace pendingEmailBanner: string = '';
  @Trace snackbar: string = '';
  @Trace closureState: AccountClosureDialogState = AccountClosureDialogState.HIDDEN;
  @Trace closureError: string = '';
  @Trace passwordProgress: boolean = false;
  @Trace sitePickerOpen: boolean = false;
  @Trace siteNames: string[] = [];
  @Trace siteIds: number[] = [];
  @Trace siteDetails: string[] = [];

  private repo: AccountSettingsRepository = accountSettingsRepository;
  private pendingEmail: string = '';
  private pendingWebAddress: string = '';
  private pendingPrimarySiteId: number = -1;

  async onPageAppear(): Promise<void> {
    await this.applyLocal();
    if (WpConnectivityHelper.hasDefaultNetwork()) {
      await this.refresh();
    }
  }

  private async applyLocal(): Promise<void> {
    const account = await this.repo.loadLocal();
    this.username = account.userName;
    this.email = this.pendingEmail.length > 0 ? this.pendingEmail : account.email;
    this.webAddress = this.pendingWebAddress.length > 0 ? this.pendingWebAddress : account.webAddress;
    this.usernameEnabled = account.userLoginCanBeChanged;
    this.emailEnabled = !account.pendingEmailChange;
    if (account.pendingEmailChange && account.newEmail.length > 0) {
      this.pendingEmailBanner = account.newEmail;
    } else {
      this.pendingEmailBanner = '';
    }
    await this.refreshPrimarySiteLabel(account.primarySiteId);
    await this.loadSitePickerData(account.primarySiteId);
  }

  private async refreshPrimarySiteLabel(siteId: number): Promise<void> {
    const sites = await siteListStore.listSites();
    const match = siteListStore.findBySiteId(sites, siteId);
    if (match !== undefined) {
      this.primarySite = match.name;
      this.primarySiteDetail = match.url;
    } else if (siteId > 0) {
      this.primarySite = String(siteId);
      this.primarySiteDetail = '';
    } else {
      this.primarySite = '';
      this.primarySiteDetail = '';
    }
  }

  private async loadSitePickerData(selectedSiteId: number): Promise<void> {
    const sites = await siteListStore.listSites();
    this.siteNames = sites.map((s) => s.name);
    this.siteIds = sites.map((s) => s.siteId);
    this.siteDetails = sites.map((s) => s.url);
    if (sites.length === 1 && selectedSiteId <= 0 && sites[0].siteId > 0) {
      this.pendingPrimarySiteId = sites[0].siteId;
    }
  }

  async refresh(): Promise<void> {
    const result = await this.repo.refreshFromServer();
    if (result.ok && result.account !== undefined) {
      this.pendingEmail = '';
      this.pendingWebAddress = '';
      await this.applyLocal();
      return;
    }
    if (result.errorKind === AccountSettingsErrorKind.REAUTH) {
      this.snackbar = 'api_disabled';
    } else if (result.errorKind !== AccountSettingsErrorKind.NONE) {
      this.snackbar = 'fetch_failed';
    }
  }

  onUsernameResult(newName: string): void {
    if (newName.length > 0) {
      this.username = newName;
      this.snackbar = 'username_changed';
    }
  }

  canSubmitEmail(value: string): boolean {
    return isValidEmail(value) && value.trim() !== this.email.trim();
  }

  canSubmitWebAddress(value: string): boolean {
    return isValidWebUrl(value) && value.trim() !== this.webAddress.trim();
  }

  canSubmitPassword(value: string): boolean {
    return isValidAccountPassword(value);
  }

  async submitEmail(value: string): Promise<boolean> {
    if (!this.canSubmitEmail(value)) {
      return false;
    }
    this.pendingEmail = value.trim();
    this.email = this.pendingEmail;
    const emailPayload: AccountSettingsUpdatePayload = { user_email: this.pendingEmail };
    const result = await this.repo.updateSetting(emailPayload);
    if (result.ok) {
      this.pendingEmail = '';
      await this.applyLocal();
      if (result.account?.pendingEmailChange) {
        this.snackbar = 'email_verify';
      }
      return true;
    }
    this.pendingEmail = '';
    await this.applyLocal();
    this.snackbar = result.errorMessage.length > 0 ? result.errorMessage : 'save_failed';
    return false;
  }

  async submitWebAddress(value: string): Promise<boolean> {
    if (!this.canSubmitWebAddress(value)) {
      return false;
    }
    this.pendingWebAddress = value.trim();
    this.webAddress = this.pendingWebAddress;
    const urlPayload: AccountSettingsUpdatePayload = { user_URL: this.pendingWebAddress };
    const result = await this.repo.updateSetting(urlPayload);
    if (result.ok) {
      this.pendingWebAddress = '';
      await this.applyLocal();
      return true;
    }
    this.pendingWebAddress = '';
    await this.applyLocal();
    this.snackbar = result.errorMessage.length > 0 ? result.errorMessage : 'save_failed';
    return false;
  }

  async submitPassword(value: string): Promise<boolean> {
    if (!this.canSubmitPassword(value)) {
      return false;
    }
    this.passwordProgress = true;
    const passwordPayload: AccountSettingsUpdatePayload = { password: value };
    const result = await this.repo.updateSetting(passwordPayload);
    this.passwordProgress = false;
    if (result.ok) {
      this.snackbar = 'password_changed';
      return true;
    }
    this.snackbar = result.errorMessage.length > 0 ? result.errorMessage : 'save_failed';
    return false;
  }

  async discardPendingEmail(): Promise<void> {
    // Android button is no-op; cancel API exists but is not wired from UI.
  }

  onPrimarySiteRowTap(): void {
    if (this.siteIds.length <= 1) {
      this.snackbar = 'primary_site_single';
      return;
    }
    this.sitePickerOpen = true;
  }

  async selectPrimarySite(index: number): Promise<void> {
    if (index < 0 || index >= this.siteIds.length) {
      return;
    }
    const siteId = this.siteIds[index];
    this.pendingPrimarySiteId = siteId;
    this.primarySite = this.siteNames[index];
    this.primarySiteDetail = this.siteDetails[index];
    this.sitePickerOpen = false;
    const sitePayload: AccountSettingsUpdatePayload = { primary_site_ID: String(siteId) };
    const result = await this.repo.updateSetting(sitePayload);
    if (!result.ok) {
      await this.applyLocal();
      this.snackbar = result.errorMessage.length > 0 ? result.errorMessage : 'save_failed';
    }
  }

  async beginAccountClosure(): Promise<void> {
    const sites = await siteListStore.listSites();
    const hasAtomic = sites.some((s) => s.isWpComAtomic === true);
    if (hasAtomic) {
      this.closureState = AccountClosureDialogState.ATOMIC_ERROR;
      return;
    }
    this.closureState = AccountClosureDialogState.CONFIRM;
  }

  hideClosure(): void {
    this.closureState = AccountClosureDialogState.HIDDEN;
    this.closureError = '';
  }

  async confirmAccountClosure(): Promise<void> {
    this.closureState = AccountClosureDialogState.CLOSING;
    const result = await this.repo.closeAccount();
    if (result.ok) {
      this.closureState = AccountClosureDialogState.SUCCESS;
      return;
    }
    this.closureError = result.errorMessage.length > 0 ? result.errorMessage : 'close_failed';
    this.closureState = AccountClosureDialogState.ERROR;
  }

  clearSnackbar(): void {
    this.snackbar = '';
  }
}