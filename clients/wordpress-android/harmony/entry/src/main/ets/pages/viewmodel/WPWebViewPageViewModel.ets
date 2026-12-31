import { AccountSessionStore } from '../../persistence/AccountSessionStore';
import { buildAutoPostHtml } from '../../plugins/jetpack/WebFormPostHtml';

export interface WPWebViewRouteParams {
  url_to_load?: string;
  url?: string;
  shareable_url?: string;
  share_subject?: string;
  authentication_url?: string;
  username?: string;
  password?: string;
  referer?: string;
  show_preview_option?: boolean;
  usage_type?: number;
}

const PREVIEW_WIDTH_MOBILE: number = 400;
const PREVIEW_WIDTH_TABLET: number = 800;
const PREVIEW_WIDTH_DESKTOP: number = 1200;

@ObservedV2
export class WPWebViewPageViewModel {
  @Trace url: string = '';
  @Trace title: string = '';
  @Trace host: string = '';
  @Trace loading: boolean = true;
  @Trace failed: boolean = false;
  @Trace canBack: boolean = false;
  @Trace canForward: boolean = false;
  @Trace showPreview: boolean = false;
  @Trace previewMode: number = 0;
  @Trace authRequired: boolean = false;
  @Trace invalidParams: boolean = false;
  @Trace directMessageRes: Resource | undefined = undefined;
  shareableUrl: string = '';
  shareSubject: string = '';
  authUrl: string = '';
  authUsername: string = '';
  authPassword: string = '';
  referer: string = '';
  private credentialPending: boolean = false;

  configure(params: WPWebViewRouteParams | undefined): void {
    const raw = params?.url_to_load ?? params?.url ?? '';
    this.shareableUrl = params?.shareable_url ?? '';
    this.shareSubject = params?.share_subject ?? '';
    this.authUrl = params?.authentication_url ?? '';
    this.authUsername = params?.username ?? '';
    this.authPassword = params?.password ?? '';
    this.referer = params?.referer ?? '';
    this.showPreview = params?.show_preview_option === true;
    const usage = params?.usage_type ?? 0;
    if (usage === 1) {
      this.directMessageRes = $r('app.string.preview_unavailable_self_hosted_sites');
      this.invalidParams = true;
      return;
    }
    if (usage === 2) {
      this.directMessageRes = $r('app.string.no_network_title');
      this.invalidParams = true;
      return;
    }
    if (raw.length === 0 || !WPWebViewPageViewModel.isValidHttpUrl(raw)) {
      this.invalidParams = true;
      return;
    }
    this.setUrl(raw);
    this.authRequired = this.authUrl.length > 0 && this.authUsername.length > 0;
    this.credentialPending = this.authRequired;
  }

  private static isValidHttpUrl(url: string): boolean {
    const match = url.match(/^https?:\/\/([^/?#]+)/i);
    return match !== null && (match[1]?.length ?? 0) > 0;
  }

  setUrl(url: string): void {
    this.url = url;
    const match = url.match(/^https?:\/\/([^/?#]+)/i);
    this.host = match ? match[1] : '';
  }

  started(): void {
    this.loading = true;
    this.failed = false;
  }

  finished(): void {
    this.loading = false;
    this.credentialPending = false;
  }

  error(): void {
    if (this.loading) {
      this.loading = false;
      this.failed = true;
    }
  }

  buildAuthPostHtml(): string | undefined {
    if (!this.authRequired || this.authUrl.length === 0) {
      return undefined;
    }
    const fields = {} as Record<string, string>;
    fields.log = this.authUsername;
    fields.pwd = this.authPassword;
    fields.redirect_to = this.url;
    const token = AccountSessionStore.getAccessToken();
    if (token.length > 0 && this.authUrl.includes('wordpress.com/wp-login.php')) {
      fields['authorization'] = `Bearer ${encodeURIComponent(token)}`;
    }
    return buildAutoPostHtml(this.authUrl, fields);
  }

  shouldPostAuthForm(): boolean {
    return this.credentialPending && this.buildAuthPostHtml() !== undefined;
  }

  shareUrl(currentWebUrl: string): string {
    if (this.shareableUrl.length > 0) {
      return this.shareableUrl;
    }
    return currentWebUrl.length > 0 ? currentWebUrl : this.url;
  }

  externalUrl(currentWebUrl: string): string {
    return currentWebUrl.length > 0 ? currentWebUrl : this.url;
  }

  previewWidthVp(): number {
    if (this.previewMode === 2) {
      return PREVIEW_WIDTH_DESKTOP;
    }
    if (this.previewMode === 1) {
      return PREVIEW_WIDTH_TABLET;
    }
    return PREVIEW_WIDTH_MOBILE;
  }

  togglePreviewMode(): void {
    this.previewMode = (this.previewMode + 1) % 3;
  }
}