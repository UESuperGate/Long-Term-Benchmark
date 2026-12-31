import { TotpSetupDialogKind } from '../model/TotpSetupPage/TotpSetupDialogKind';

export type TotpSetupBeginMockResult = 'success' | 'network_failure' | 'max_apps';

@ObservedV2
export class TotpSetupPageViewModel {
  /** STATE-CONST: switch mock beginSetup branch without changing default success path. */
  static readonly MOCK_BEGIN_RESULT: TotpSetupBeginMockResult = 'success';

  @Trace setupKey: string = '';
  @Trace loading: boolean = true;
  @Trace dialogKind: TotpSetupDialogKind = 'none';
  @Trace maxAuthenticatorApps: number = 5;

  private setupUri: string = '';
  private clipboardKey: string = '';
  private initialized: boolean = false;

  canContinue(): boolean {
    return !this.loading && this.setupKey.length > 0;
  }

  initialize(): void {
    if (this.initialized) {
      return;
    }
    this.initialized = true;
    this.beginSetup();
  }

  onNavigateBackClicked(): void {
    // Action handled in page: pathStack.pop()
  }

  onOpenTotpAppClicked(): string {
    return this.setupUri;
  }

  onCopyKeyClicked(): string {
    return this.clipboardKey;
  }

  onNoTotpAppFound(): void {
    // Toast handled in page.
  }

  onContinueClicked(): void {
    // Navigation handled in page.
  }

  onDialogDismissed(): void {
    this.dialogKind = 'none';
    // Navigation back handled in page after dismiss.
  }

  private beginSetup(): void {
    // TODO(data-layer): TotpRepository.beginSetup(accountName) — TotpSetupViewModel.kt:78-93.
    switch (TotpSetupPageViewModel.MOCK_BEGIN_RESULT) {
      case 'max_apps':
        this.loading = false;
        this.dialogKind = 'max_apps';
        break;
      case 'network_failure':
        this.loading = false;
        this.dialogKind = 'network_failure';
        break;
      default:
        this.setupUri =
          'otpauth://totp/Signal:2026-01-01?secret=KVZ7WL3FDDWJZMTOB7PLZPKVRFD4LYSX&issuer=Signal&algorithm=SHA1&digits=6&period=30';
        this.clipboardKey = 'KVZ7WL3FDDWJZMTOB7PLZPKVRFD4LYSX';
        this.setupKey = 'KVZ7 WL3F DDWJ ZMTO B7PL ZPKV RFD4 LYSX';
        this.loading = false;
        break;
    }
  }
}