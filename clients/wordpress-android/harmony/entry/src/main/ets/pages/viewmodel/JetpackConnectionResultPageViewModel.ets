import { parseJetpackConnectionSource, JetpackConnectionSource } from '../../plugins/jetpack/JetpackConnectionSource';
import { AccountSessionStore } from '../../persistence/AccountSessionStore';
import { JetpackSiteSnapshot, resolveSiteFromParams, SiteRouteParams } from '../../sites/repository/SiteRepository';

@ObservedV2
export class JetpackConnectionResultPageViewModel {
  @Trace source: JetpackConnectionSource = '';
  reason: string = '';
  @Trace site: JetpackSiteSnapshot | undefined = undefined;
  @Trace hasUri: boolean = false;
  @Trace signedIn: boolean = false;
  fromExternalLink: boolean = false;

  initialize(uri: string, siteParams?: SiteRouteParams, signedInHint?: boolean): void {
    this.hasUri = uri.length > 0;
    this.signedIn = signedInHint ?? AccountSessionStore.isSignedIn();
    this.source = parseJetpackConnectionSource(this.query(uri, 'source'));
    this.reason = this.query(uri, 'reason');
    this.site = resolveSiteFromParams(siteParams);
    if (this.site !== undefined) {
      const merged: SiteRouteParams = {
        siteUrl: this.site.url,
        siteId: siteParams?.siteId,
        localId: siteParams?.localId,
        username: siteParams?.username,
        password: siteParams?.password,
        loginUrl: siteParams?.loginUrl,
        isJetpackInstalled: siteParams?.isJetpackInstalled,
        isJetpackConnected: siteParams?.isJetpackConnected
      };
      this.site = resolveSiteFromParams(merged);
    }
    this.fromExternalLink = uri.startsWith('wordpress://');
  }

  private query(uri: string, key: string): string {
    const start = uri.indexOf('?');
    if (start < 0) return '';
    const fields = uri.substring(start + 1).split('#')[0].split('&');
    for (const field of fields) {
      const separator = field.indexOf('=');
      const name = separator < 0 ? field : field.substring(0, separator);
      if (name === key) {
        try {
          return decodeURIComponent(separator < 0 ? '' : field.substring(separator + 1).replace(/\+/g, ' '));
        } catch (_) {
          return '';
        }
      }
    }
    return '';
  }
}