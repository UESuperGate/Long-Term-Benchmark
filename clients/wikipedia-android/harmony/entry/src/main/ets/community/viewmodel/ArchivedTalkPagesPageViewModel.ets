import { ArchivedTalkPageRow } from '../model/ArchivedTalkPagesPage/ArchivedTalkPageRow'
import { TalkApi, TalkPageInfo } from '../model/TalkApi'

@ObservedV2
export class ArchivedTalkPagesPageViewModel {
  @Trace title: string = ''
  @Trace prefixedTitle: string = ''
  @Trace languageCode: string = ''
  @Trace loading: boolean = true
  @Trace loadingMore: boolean = false
  @Trace error: string = ''
  @Trace appendError: string = ''
  @Trace endOfPagination: boolean = false
  @Trace rows: ArchivedTalkPageRow[] = []
  private api: TalkApi = new TalkApi()
  private nextOffset: number = 0

  configure(prefixedTitle: string, displayTitle: string, languageCode: string): void {
    this.prefixedTitle = prefixedTitle
    this.title = displayTitle.replace(/^(?:User talk|Talk):/i, '')
    this.languageCode = languageCode
    this.api = new TalkApi(languageCode || 'en')
    this.reload()
  }

  async reload(): Promise<void> {
    this.loading = true
    this.loadingMore = false
    this.error = ''
    this.appendError = ''
    this.endOfPagination = false
    this.nextOffset = 0
    await this.fetch(false)
  }

  private async fetch(append: boolean): Promise<void> {
    try {
      const response = await this.api.archives(this.prefixedTitle, this.nextOffset, 30)
      const rows = (response.query?.pages || []).filter((page: TalkPageInfo) => !!page.title)
        .map((page: TalkPageInfo) => new ArchivedTalkPageRow(page.title || '',
          page.varianttitles?.[this.languageCode] || page.title || '', page.description || '',
          page.thumbnail?.source || ''))
      this.nextOffset = response.continue?.gpsoffset || 0
      if (append) this.appendRows(rows, this.nextOffset === 0)
      else this.setRows(rows, this.nextOffset === 0)
    } catch (error) { this.setError((error as Error).message, append) }
  }

  setRows(rows: ArchivedTalkPageRow[], isLastPage: boolean): void {
    this.rows = rows
    this.loading = false
    this.loadingMore = false
    this.error = ''
    this.appendError = ''
    this.endOfPagination = isLastPage
  }

  appendRows(rows: ArchivedTalkPageRow[], isLastPage: boolean): void {
    this.rows = this.rows.concat(rows)
    this.loadingMore = false
    this.appendError = ''
    this.endOfPagination = isLastPage
  }

  setError(error: string, append: boolean): void {
    this.loading = false
    this.loadingMore = false
    if (append) {
      this.appendError = error
    } else {
      this.error = error
    }
  }

  async loadMore(): Promise<void> {
    if (this.loading || this.loadingMore || this.endOfPagination) return
    this.loadingMore = true
    this.appendError = ''
    await this.fetch(true)
  }
}
