import { EditHistoryRevision, EditHistoryStats } from '../model/EditHistoryListPage/EditHistoryRevision'
import { EditHistoryRepository } from '../model/EditHistoryListPage/EditHistoryRepository'

@ObservedV2
export class EditHistoryListPageViewModel {
  @Trace pageTitle: string = ''
  @Trace languageCode: string = ''
  @Trace stats: EditHistoryStats | undefined = undefined
  @Trace revisions: EditHistoryRevision[] = []
  @Trace loading: boolean = true
  @Trace loadingMore: boolean = false
  @Trace error: string = ''
  @Trace appendError: string = ''
  @Trace endOfPagination: boolean = false
  @Trace comparing: boolean = false
  @Trace selectedFrom: number = -1
  @Trace selectedTo: number = -1
  @Trace searchActive: boolean = false
  @Trace currentQuery: string = ''
  @Trace filterType: string = ''
  private continuation: string = ''

  configure(pageTitle: string, languageCode: string): void {
    this.pageTitle = pageTitle
    this.languageCode = languageCode
    this.reload()
  }

  async reload(): Promise<void> {
    this.loading = true
    this.error = ''
    this.appendError = ''
    this.continuation = ''
    try {
      const batch = await EditHistoryRepository.batch(this.languageCode, this.pageTitle)
      this.continuation = batch.next
      this.stats = EditHistoryRepository.stats(batch.pageId, batch.rows)
      this.setRevisions(batch.rows, !batch.next)
    } catch (error) { this.setError(String(error), false) }
  }

  setRevisions(rows: EditHistoryRevision[], isLastPage: boolean): void {
    this.revisions = rows
    this.loading = false
    this.endOfPagination = isLastPage
  }

  setError(message: string, append: boolean): void {
    this.loading = false
    this.loadingMore = false
    if (append) this.appendError = message
    else this.error = message
  }

  async loadMore(): Promise<void> {
    if (this.loading || this.loadingMore || this.endOfPagination) return
    this.loadingMore = true
    try {
      const batch = await EditHistoryRepository.batch(this.languageCode, this.pageTitle, this.continuation)
      this.continuation = batch.next
      this.revisions = this.revisions.concat(batch.rows)
      this.endOfPagination = !batch.next
      this.loadingMore = false
    } catch (error) { this.setError(String(error), true) }
  }

  toggleCompare(): void {
    this.comparing = !this.comparing
    if (!this.comparing) { this.selectedFrom = -1; this.selectedTo = -1 }
  }

  toggleRevision(revId: number): boolean {
    if (this.selectedFrom === revId) { this.selectedFrom = -1; return true }
    if (this.selectedTo === revId) { this.selectedTo = -1; return true }
    if (this.selectedFrom < 0) { this.selectedFrom = revId; return true }
    if (this.selectedTo < 0) { this.selectedTo = revId; return true }
    return false
  }

  selectedState(revId: number): number {
    if (!this.comparing) return 0
    if (this.selectedFrom === revId) return 2
    if (this.selectedTo === revId) return 3
    return 1
  }

  selectFilter(value: string): void { this.filterType = value }

  visibleRevisions(): EditHistoryRevision[] {
    const query = this.currentQuery.toLowerCase()
    return this.revisions.filter((row: EditHistoryRevision) => {
      if (this.filterType === 'editors' && (row.isAnon || row.isTemp)) return false
      if (this.filterType === 'anonymous' && !row.isAnon && !row.isTemp) return false
      return !query || row.comment.toLowerCase().includes(query) || row.contentMain.toLowerCase().includes(query) || row.user.toLowerCase().includes(query)
    })
  }

  selectedTime(revId: number): string {
    const row = this.revisions.find((item: EditHistoryRevision) => item.revId === revId)
    return row ? row.timeStamp : ''
  }
}
