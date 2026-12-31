import { PreviewUrlData } from '../model/SiteCreationPreviewPage/PreviewUrlData';

export type SitePreviewPhase = 'shimmer' | 'content' | 'web_error' | 'site_not_created' | 'site_not_found';

/**
 * Port of SitePreviewViewModel. On Android it is activity-scoped; the shell can share one instance across steps.
 */
@ObservedV2
export class SiteCreationPreviewPageViewModel {
  @Trace phase: SitePreviewPhase = 'shimmer';
  /** Mirrors SiteCreationState.domain?.isFree; default true matches the default WordPress wizard. */
  @Trace isFree: boolean = true;
  @Trace urlData: PreviewUrlData = SiteCreationPreviewPageViewModel.mockUrlData();
  /** Loaded in the Web component; SitePreviewViewModel.preloadPreview. */
  @Trace webLoadUrl: string = SiteCreationPreviewPageViewModel.mockUrlData().fullUrl;

  private started: boolean = false;

  static mockUrlData(): PreviewUrlData {
    // Fallback when SiteCreationState is not wired; host may inject url via initialize().
    const data: PreviewUrlData = new PreviewUrlData();
    data.shortUrl = 'mynewsite.wordpress.com';
    data.fullUrl = 'https://mynewsite.wordpress.com';
    data.subDomainStart = 0;
    data.subDomainEnd = 'mynewsite'.length;
    data.domainStart = data.subDomainEnd;
    data.domainEnd = data.shortUrl.length;
    return data;
  }

  initializeFromSiteUrl(siteUrl: string): void {
    const data: PreviewUrlData = new PreviewUrlData();
    const shortUrl = siteUrl.replace(/^https?:\/\//, '').replace(/\/$/, '');
    data.shortUrl = shortUrl;
    data.fullUrl = siteUrl.includes('://') ? siteUrl : `https://${siteUrl}`;
    data.subDomainStart = 0;
    const dot = shortUrl.indexOf('.');
    data.subDomainEnd = dot > 0 ? dot : shortUrl.length;
    data.domainStart = data.subDomainEnd;
    data.domainEnd = shortUrl.length;
    this.urlData = data;
    this.webLoadUrl = data.fullUrl;
  }

  start(siteCreated: boolean = true, isFree: boolean = true, siteFoundInDb: boolean = true): void {
    if (this.started) {
      return;
    }
    this.started = true;
    this.isFree = isFree;
    if (!siteCreated) {
      this.phase = 'site_not_created';
      return;
    }
    if (!siteFoundInDb) {
      this.onSiteNotFoundInDb();
      return;
    }
    this.urlData = SiteCreationPreviewPageViewModel.mockUrlData();
    this.webLoadUrl = this.urlData.fullUrl;
    this.phase = 'shimmer';
  }

  onUrlLoaded(): void {
    if (this.phase !== 'content') {
      this.phase = 'content';
    }
  }

  onWebViewError(): void {
    if (this.phase !== 'site_not_created' && this.phase !== 'site_not_found') {
      this.phase = 'web_error';
    }
  }

  onSiteNotFoundInDb(): void {
    this.phase = 'site_not_found';
  }

  onOkClicked(): void {
    // TODO(data-layer): SiteCreationTracker.trackPreviewOkButtonTapped; return Created result to SiteCreationMainVM.
  }

  showCaption(): boolean {
    return !this.isFree && this.phase !== 'site_not_created';
  }

  showWebView(): boolean {
    return this.phase === 'content';
  }

  showWebError(): boolean {
    return this.phase === 'web_error' || this.phase === 'site_not_created' || this.phase === 'site_not_found';
  }

  showShimmer(): boolean {
    return this.phase === 'shimmer';
  }

  usesGenericCreationErrorCopy(): boolean {
    return this.phase === 'site_not_created' || this.phase === 'site_not_found';
  }

}