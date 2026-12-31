import { buildJetpackConnectUrl, parseJetpackConnectionSource, JetpackConnectionSource } from '../../plugins/jetpack/JetpackConnectionSource';
import { JetpackSiteSnapshot, resolveSiteFromParams, SiteRouteParams } from '../../sites/repository/SiteRepository';
import { AccountSessionStore } from '../../persistence/AccountSessionStore';

@ObservedV2
export class JetpackConnectionWebViewPageViewModel {
  @Trace url: string = '';
  @Trace title: string = '';
  @Trace site: JetpackSiteSnapshot | undefined = undefined;
  source: JetpackConnectionSource = '';
  @Trace loading: boolean = false;
  @Trace failed: boolean = false;
  @Trace authRequired: boolean = false;
  @Trace mainFrameOnlyError: boolean = true;
  redirect: string = '';
  useGlobalUser: boolean = false;

  initialize(
    url: string,
    siteParams: SiteRouteParams | undefined,
    source: string,
    title: string,
    useGlobalUser: boolean
  ): void {
    this.site = resolveSiteFromParams(siteParams);
    this.source = parseJetpackConnectionSource(source);
    this.title = title;
    this.useGlobalUser = useGlobalUser;
    const siteUrl = this.site?.url ?? siteParams?.siteUrl ?? '';
    if (url.length === 0 && siteUrl.length > 0) {
      this.url = buildJetpackConnectUrl(siteUrl, this.source);
    } else {
      this.url = url;
    }
    this.authRequired = this.useGlobalUser;
    this.loading = this.url.length > 0 && !this.authRequired;
  }

  async wpComLoginPostFields(redirectTo: string): Promise<Record<string, string>> {
    const userName = await AccountSessionStore.getAccountUserName();
    const fields = {} as Record<string, string>;
    fields.log = userName;
    fields.pwd = '';
    fields.redirect_to = redirectTo;
    return fields;
  }

  siteCredentialPostFields(redirectTo: string): Record<string, string> {
    const fields = {} as Record<string, string>;
    fields.log = this.site?.username ?? '';
    fields.pwd = this.site?.password ?? '';
    fields.redirect_to = redirectTo;
    return fields;
  }

  host(url: string): string {
    const match = url.match(/^https?:\/\/([^\/?#]+)/i);
    return match ? match[1].toLowerCase() : '';
  }

  extractRedirect(url: string): string {
    const match = url.match(/[?&]redirect_to=([^&#]*)/);
    if (!match) {
      return '';
    }
    try {
      const decoded = decodeURIComponent(match[1].replace(/\+/g, ' '));
      return decoded.startsWith('/jetpack') ? `https://wordpress.com${decoded}` : decoded;
    } catch (_) {
      return '';
    }
  }

  started(): void {
    this.loading = true;
    this.failed = false;
  }

  finished(): void {
    this.loading = false;
  }

  error(isMainFrame: boolean = true): void {
    if (this.mainFrameOnlyError && !isMainFrame) {
      return;
    }
    this.loading = false;
    this.failed = true;
  }
}