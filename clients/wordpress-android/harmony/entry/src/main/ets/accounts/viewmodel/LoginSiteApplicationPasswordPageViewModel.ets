import { siteDiscoveryService, DiscoveryOutcomeKind } from '../service/SiteDiscoveryService';
import { WpConnectivityHelper } from '../service/WpConnectivityHelper';
import { wpComLoginService } from '../service/WpComLoginService';
import { ApplicationPasswordResultBus } from '../service/ApplicationPasswordResultBus';

@ObservedV2
export class LoginSiteApplicationPasswordPageViewModel {
  @Trace siteAddress: string = '';
  @Trace error: string = '';
  @Trace discovering: boolean = false;

  cleanedAddress(): string {
    return this.siteAddress.trim().replace(/[\r\n]/g, '');
  }

  isValid(): boolean {
    const value = this.cleanedAddress();
    return value.length > 0 && value.includes('.') &&
      /^(https?:\/\/)?[^\s\/:]+\.[^\s\/:]+(?::[0-9]+)?(?:[\/?#][^\s]*)?$/i.test(value);
  }

  clearError(): void {
    this.error = '';
  }

  private normalizeUrl(): string {
    let value = this.cleanedAddress();
    if (!value.includes('://')) {
      value = `https://${value}`;
    }
    return value;
  }

  private isWpCom(url: string): boolean {
    return url.toLowerCase().includes('wordpress.com');
  }

  async continueLogin(): Promise<'oauth' | 'app_password' | 'error' | 'noop'> {
    if (!this.isValid()) {
      return 'noop';
    }
    if (!WpConnectivityHelper.hasDefaultNetwork()) {
      return 'noop';
    }
    const normalized = this.normalizeUrl();
    if (this.isWpCom(normalized)) {
      return 'oauth';
    }
    this.discovering = true;
    const discovery = await siteDiscoveryService.discover(normalized);
    this.discovering = false;
    if (discovery.kind === DiscoveryOutcomeKind.AUTHORIZATION_URL && discovery.authorizationUrl !== undefined) {
      ApplicationPasswordResultBus.setAuthorizationUrl(discovery.authorizationUrl);
      return 'app_password';
    }
    if (discovery.kind === DiscoveryOutcomeKind.WPCOM_OAUTH) {
      return 'oauth';
    }
    this.error = 'discovery_failed';
    return 'error';
  }

  async oauthAuthorizeUrl(): Promise<string> {
    return await wpComLoginService.buildAuthorizeUrl();
  }
}