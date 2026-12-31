import {
  SiteCreationDomainInput,
  SiteCreationPlansContentPhase,
  SiteCreationPlansErrorKind,
  SiteCreationPlansWebModel
} from '../model/SiteCreationPlansPage/SiteCreationPlansModels';
import { PlanModel } from '../model/SiteCreationPlansPage/PlanModel';
import { AccountSessionStore } from '../../persistence/AccountSessionStore';
import { isNetworkAvailable } from '../../connectivity/WpNetworkAvailability';

const SCHEME: string = 'https';
const AUTHORITY: string = 'wordpress.com';
const JETPACK_APP_PATH: string = 'jetpack-app';
const PLANS_PATH: string = 'plans';
const PLAN_ID_PARAM: string = 'plan_id';
const PLAN_SLUG_PARAM: string = 'plan_slug';
const DOMAIN_NAME_PARAM: string = 'domain_name';
const PAID_DOMAIN_NAME: string = 'paid_domain_name';
const JETPACK_APP_PLANS_PREFIX: string = 'https://wordpress.com/jetpack-app/plans';
const CALYPSO_ERROR_SNIPPET: string = 'Uncaught TypeError: window.AppBoot is not a function';

@ObservedV2
export class SiteCreationPlansPageViewModel {
  @Trace contentPhase: SiteCreationPlansContentPhase = 'preparing';
  @Trace pageUrl: string = '';
  @Trace userAgent: string = '';
  @Trace errorKind: SiteCreationPlansErrorKind | null = null;

  requestedUrl: string = '';
  private mainFrameFailed: boolean = false;
  private domain: SiteCreationDomainInput = new SiteCreationDomainInput('preview.wordpress.com', true);

  start(domain: SiteCreationDomainInput): void {
    this.domain = domain;
    this.showPlans();
  }

  retryFromError(): void {
    this.showPlans();
  }

  shouldShowWeb(): boolean {
    return this.pageUrl.length > 0 &&
      (this.contentPhase === 'webview_loading' || this.contentPhase === 'webview_loaded');
  }

  showLoadingOverlay(): boolean {
    return this.contentPhase === 'preparing' ||
      this.contentPhase === 'webview_loading';
  }

  pageStarted(url: string): void {
    this.requestedUrl = url;
    this.mainFrameFailed = false;
  }

  onUrlLoaded(): void {
    if (this.mainFrameFailed) {
      return;
    }
    this.contentPhase = 'webview_loaded';
  }

  onWebViewError(): void {
    this.mainFrameFailed = true;
    this.setGenericError();
  }

  onCalypsoConsoleMessage(message: string): void {
    if (message.indexOf(CALYPSO_ERROR_SNIPPET) >= 0) {
      this.onCalypsoError();
    }
  }

  onCalypsoError(): void {
    // Mirrors SiteCreationPlansViewModel.onCalypsoError — free plan with wizard domain.
    this.postCreateSite(new PlanModel(null, null), this.domain.domainName);
  }

  handleOverrideUrl(url: string): 'allow' | 'block' | 'plan_selected' {
    if (url.startsWith(JETPACK_APP_PLANS_PREFIX)) {
      const planSlug: string = SiteCreationPlansPageViewModel.readQuery(url, 'plan_slug');
      if (planSlug.length > 0) {
        return 'plan_selected';
      }
      return 'allow';
    }
    return 'block';
  }

  onPlanNavigation(url: string): void {
    const planIdRaw: string = SiteCreationPlansPageViewModel.readQuery(url, PLAN_ID_PARAM);
    let planId: number = 0;
    if (planIdRaw.length > 0) {
      planId = Number.parseInt(planIdRaw, 10);
      if (Number.isNaN(planId)) {
        planId = 0;
      }
    }
    const planSlug: string = SiteCreationPlansPageViewModel.readQuery(url, PLAN_SLUG_PARAM);
    const domainFromUrl: string = SiteCreationPlansPageViewModel.readQuery(url, DOMAIN_NAME_PARAM);
    const domainOverride: string | null = domainFromUrl.length > 0 ? domainFromUrl : null;
    this.postCreateSite(new PlanModel(planId, planSlug), domainOverride);
  }

  private postCreateSite(plan: PlanModel | null, domainName: string | null): void {
    if (this.onCreateSiteRequested !== undefined) {
      this.onCreateSiteRequested(plan, domainName);
    }
  }

  onCreateSiteRequested?: (plan: PlanModel | null, domainName: string | null) => void;

  private showPlans(): void {
    this.contentPhase = 'preparing';
    this.errorKind = null;
    this.pageUrl = '';
    if (!this.checkForInternetConnectivityAndPostErrorIfNeeded()) {
      return;
    }
    if (!this.validateAndPostErrorIfNeeded()) {
      return;
    }
    this.launchPlans();
  }

  private launchPlans(): void {
    const url: string = this.createUrl();
    const addressToLoad: string = this.prepareAddressToLoad(url);
    const model: SiteCreationPlansWebModel = new SiteCreationPlansWebModel(
      true,
      true,
      this.mockUserAgent(),
      url,
      addressToLoad
    );
    this.userAgent = model.userAgent;
    this.pageUrl = model.url;
    this.requestedUrl = model.url;
    this.contentPhase = 'webview_loading';
  }

  private createUrl(): string {
    let url: string = `${SCHEME}://${AUTHORITY}/${JETPACK_APP_PATH}/${PLANS_PATH}`;
    if (!this.domain.isFree) {
      url = `${url}?${PAID_DOMAIN_NAME}=${encodeURIComponent(this.domain.domainName)}`;
    }
    return url;
  }

  private prepareAddressToLoad(url: string): string {
    // TODO(data-layer): WPWebViewActivity.getAuthenticationPostData + custom-domain url rewrite via siteStore.
    return url;
  }

  private validateAndPostErrorIfNeeded(): boolean {
    // TODO(data-layer): accountStore userName + accessToken; default mock assumes a signed-in session.
    const mockSignedIn: boolean = AccountSessionStore.isSignedIn();
    if (!mockSignedIn) {
      this.setGenericError();
      return false;
    }
    return true;
  }

  private checkForInternetConnectivityAndPostErrorIfNeeded(): boolean {
    const mockOnline: boolean = isNetworkAvailable();
    if (!mockOnline) {
      this.errorKind = 'no_network';
      this.contentPhase = 'error_no_network';
      this.pageUrl = '';
      return false;
    }
    return true;
  }

  private setGenericError(): void {
    this.errorKind = 'generic';
    this.contentPhase = 'error_generic';
    this.pageUrl = '';
  }

  loadAddressForWeb(): string {
    // TODO(data-layer): postUrl(WPCOM_LOGIN_URL, addressToLoad bytes) after authentication form body is built.
    return this.pageUrl.length > 0 ? this.pageUrl : 'about:blank';
  }

  private mockUserAgent(): string {
    return 'WordPress/WordPress-Android';
  }

  private static readQuery(url: string, name: string): string {
    const pattern: string = '[?&]' + name + '=([^&#]*)';
    const regex: RegExp = new RegExp(pattern);
    const match: RegExpExecArray | null = regex.exec(url);
    if (match === null || match[1] === undefined) {
      return '';
    }
    try {
      return decodeURIComponent(match[1]);
    } catch (_error) {
      return match[1];
    }
  }
}