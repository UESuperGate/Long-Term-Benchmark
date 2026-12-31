export interface GutenbergWebViewPageParams {
  blockId?: string;
  blockTitle?: string;
  blockContent?: string;
  siteUrl?: string;
  authenticated?: boolean;
}

@ObservedV2
export class WPGutenbergWebViewPageViewModel {
  @Trace blockId: string = '';
  @Trace blockTitle: string = '';
  @Trace blockContent: string = '';
  @Trace urlToLoad: string = '';

  initialize(params: GutenbergWebViewPageParams): void {
    this.blockId = params.blockId ?? '';
    this.blockTitle = params.blockTitle ?? '';
    this.blockContent = params.blockContent ?? '';
    // TODO(data-layer): the caller must complete the WordPress login flow first.
    this.urlToLoad = params.authenticated && params.siteUrl
      ? params.siteUrl.replace(/\/$/, '') + '/wp-admin/post-new.php'
      : '';
  }
}
