export interface SingleWebViewParams {
  url?: string
  goBack?: boolean
  isWebForm?: boolean
  pageContentInfo?: string
  title?: string
}

@ObservedV2
export class SingleWebViewPageViewModel {
  @Trace targetUrl: string = ''
  @Trace currentUrl: string = ''
  @Trace loading: boolean = true
  @Trace showBackButton: boolean = false
  @Trace isWebForm: boolean = false
  @Trace wasFormSubmitted: boolean = false
  @Trace pageTitleToLoadOnBackPress: string = ''
  @Trace pageContentInfo: string = ''

  load(params: SingleWebViewParams): void {
    this.targetUrl = params.url ?? ''
    this.currentUrl = ''
    this.showBackButton = params.goBack ?? false
    this.isWebForm = params.isWebForm ?? false
    this.wasFormSubmitted = false
    this.pageTitleToLoadOnBackPress = params.title ?? ''
    this.pageContentInfo = params.pageContentInfo ?? ''
    this.loading = true
  }

  pageStarted(): void {
    this.loading = true
  }

  pageFinished(url: string): void {
    this.currentUrl = url
    this.loading = false
    if (this.isWebForm && this.wasFormSubmitted) {
      this.showBackButton = true
    }
  }
}
