import { qrCodeAuthRepository, QRDeepLinkTokens } from '../service/QRCodeAuthRepository';
import { WpConnectivityHelper } from '../service/WpConnectivityHelper';

export type QRAuthScreen = 'scanning' | 'loading' | 'validated' | 'authenticating' | 'done' | 'invalid' | 'expired' |
  'offline' | 'failed' | 'timeout';

@ObservedV2
export class QRCodeAuthPageViewModel {
  @Trace screen: QRAuthScreen = 'scanning';
  @Trace browser: string = '';
  @Trace location: string = '';
  private data: string = '';
  private token: string = '';
  private pendingScanText: string = '';

  scanAgain(): void {
    this.data = '';
    this.token = '';
    this.screen = 'scanning';
  }

  async handleScanResult(text: string): Promise<void> {
    this.screen = 'loading';
    await this.handlePayload(qrCodeAuthRepository.parseScannerText(text));
  }

  async handleDeepLink(uri: string): Promise<void> {
    this.screen = 'loading';
    await this.handlePayload(qrCodeAuthRepository.parseDeepLink(uri));
  }

  ingestScanPayload(payload: Record<string, Object> | undefined | null): void {
    if (payload === undefined || payload === null) {
      this.screen = 'invalid';
      return;
    }
    const status = String(payload['status'] ?? '');
    if (status === 'Exit' || status === 'NavigateUp') {
      this.screen = 'invalid';
      return;
    }
    if (status === 'Failure') {
      const err = String(payload['errorType'] ?? '');
      if (err === 'ScanTimeout') {
        this.screen = 'timeout';
      } else {
        this.screen = 'invalid';
      }
      return;
    }
    if (status === 'Success') {
      const raw = String(payload['rawValue'] ?? '');
      if (raw.length === 0) {
        this.screen = 'invalid';
        return;
      }
      void this.handleScanResult(raw);
      return;
    }
    this.screen = 'invalid';
  }

  scanReceived(): void {
    if (this.pendingScanText.length > 0) {
      void this.handleScanResult(this.pendingScanText);
      this.pendingScanText = '';
      return;
    }
    this.screen = 'invalid';
  }

  setDeepLink(uri: string): void {
    void this.handleDeepLink(uri);
  }

  private async handlePayload(payload: QRDeepLinkTokens | undefined): Promise<void> {
    if (payload === undefined) {
      this.screen = 'invalid';
      return;
    }
    if (!WpConnectivityHelper.hasDefaultNetwork()) {
      this.screen = 'offline';
      return;
    }
    this.data = payload.data;
    this.token = payload.token;
    const validate = await qrCodeAuthRepository.validate(this.data, this.token);
    if (!validate.ok) {
      const kind = validate.errorKind ?? 'invalid';
      if (kind === 'expired') { this.screen = 'expired'; }
      else if (kind === 'auth_failed') { this.screen = 'failed'; }
      else { this.screen = 'invalid'; }
      return;
    }
    this.browser = validate.browser ?? '';
    this.location = validate.location ?? '';
    this.screen = 'validated';
  }

  async authenticate(): Promise<void> {
    if (this.data.length === 0 || this.token.length === 0) {
      this.screen = 'invalid';
      return;
    }
    if (!WpConnectivityHelper.hasDefaultNetwork()) {
      this.screen = 'offline';
      return;
    }
    this.screen = 'authenticating';
    const result = await qrCodeAuthRepository.authenticate(this.data, this.token);
    if (result.ok && result.authenticated) {
      this.data = '';
      this.token = '';
      this.screen = 'done';
      return;
    }
    this.screen = 'failed';
  }
}