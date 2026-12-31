import { applicationPasswordService } from '../service/ApplicationPasswordService';
import { SiteCredentialRecord, siteCredentialsStore } from '../service/SiteCredentialsStore';
import { siteDiscoveryService, DiscoveryOutcomeKind } from '../service/SiteDiscoveryService';
import { ApplicationPasswordResultBus } from '../service/ApplicationPasswordResultBus';

@ObservedV2
export class ApplicationPasswordDialogViewModel {
  @Trace loading: boolean = false;
  @Trace learnMoreExpanded: boolean = false;
  @Trace error: string = '';

  expandLearnMore(): void {
    this.learnMoreExpanded = true;
  }

  async createFromSite(site: SiteCredentialRecord): Promise<'ok' | 'manual' | 'error'> {
    this.loading = true;
    this.error = '';
    const result = await applicationPasswordService.createForSite(site);
    this.loading = false;
    if (result.ok) {
      return 'ok';
    }
    if (result.manualAuthorizationUrl !== undefined) {
      ApplicationPasswordResultBus.setAuthorizationUrl(result.manualAuthorizationUrl);
      return 'manual';
    }
    this.error = 'generic_error';
    return 'error';
  }

  async loginForSiteUrl(siteUrl: string): Promise<'ok' | 'error'> {
    if (siteUrl.trim().length === 0) {
      this.error = 'generic_error';
      return 'error';
    }
    this.loading = true;
    const discovery = await siteDiscoveryService.discover(siteUrl);
    this.loading = false;
    if (discovery.kind === DiscoveryOutcomeKind.AUTHORIZATION_URL && discovery.authorizationUrl !== undefined) {
      ApplicationPasswordResultBus.setAuthorizationUrl(discovery.authorizationUrl);
      return 'ok';
    }
    this.error = 'generic_error';
    return 'error';
  }
}

export async function resolveSiteFromParam(extraSite: Record<string, Object> | undefined): Promise<SiteCredentialRecord | undefined> {
  if (extraSite === undefined) {
    return undefined;
  }
  const siteUrl = String(extraSite['url'] ?? extraSite['siteUrl'] ?? '');
  const localSiteId = Number(extraSite['localSiteId'] ?? extraSite['siteId'] ?? 0);
  const username = String(extraSite['username'] ?? '');
  const loginPassword = String(extraSite['password'] ?? extraSite['loginPassword'] ?? '');
  const applicationPassword = String(extraSite['applicationPassword'] ?? '');
  const apiRoot = String(extraSite['apiRoot'] ?? extraSite['wpApiRestUrl'] ?? '');
  if (siteUrl.length === 0) {
    return undefined;
  }
  const existing = await siteCredentialsStore.findByUrl(siteUrl);
  if (existing !== undefined) {
    return existing;
  }
  return { localSiteId, siteUrl, apiRoot, username, loginPassword, applicationPassword };
}