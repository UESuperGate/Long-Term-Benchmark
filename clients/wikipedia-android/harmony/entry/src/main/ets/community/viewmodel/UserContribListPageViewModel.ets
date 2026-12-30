import { UserContribRow, UserContribStats } from '../model/UserContribListPage/UserContribRow'
import { UserContribRepository } from '../model/UserContribListPage/UserContribRepository'
import { CommunityPreferences } from '../../shared/CommunityPreferences'
import { common } from '@kit.AbilityKit'

@ObservedV2
export class UserContribListPageViewModel {
  @Trace userName: string = ''
  @Trace languageCode: string = ''
  @Trace stats: UserContribStats | undefined = undefined
  @Trace rows: UserContribRow[] = []
  @Trace loading: boolean = true
  @Trace refreshing: boolean = false
  @Trace loadingMore: boolean = false
  @Trace error: string = ''
  @Trace appendError: string = ''
  @Trace endOfPagination: boolean = false
  @Trace searchActive: boolean = false
  @Trace currentQuery: string = ''
  @Trace excludedFilterCount: number = 0
  private continuation: string = ''
  private excluded: number[] = []
  private context?: common.Context

  async configure(userName: string, languageCode: string = '', context?: common.Context): Promise<void> {
    this.context = context
    this.userName = userName
    this.languageCode = languageCode
    await this.readFilters()
    await this.reload()
  }

  private async readFilters(): Promise<void> {
    if (!this.context) return
    const store = await CommunityPreferences.open(this.context)
    this.languageCode = await store.get('userContribFilterLangCode', this.languageCode || 'en') as string
    const raw = await CommunityPreferences.strings(this.context, 'userContribFilterNamespaces', [])
    this.excluded = raw.map((value: string) => Number(value)).filter((value: number) => Number.isInteger(value))
    this.excludedFilterCount = this.excluded.length
  }

  async reload(): Promise<void> {
    this.loading = true
    this.error = ''
    this.appendError = ''
    this.continuation = ''
    try {
      const batch = await UserContribRepository.batch(this.languageCode, this.userName, this.excluded)
      this.continuation = batch.next
      this.setRows(batch.rows, !batch.next)
      try { this.stats = await UserContribRepository.stats(this.languageCode, this.userName) } catch (_) {}
    } catch (error) { this.setError(String(error)) }
  }

  setRows(rows: UserContribRow[], isLastPage: boolean): void {
    this.rows = rows
    this.loading = false
    this.refreshing = false
    this.loadingMore = false
    this.endOfPagination = isLastPage
  }

  setStats(stats: UserContribStats): void { this.stats = stats }

  setError(message: string, append: boolean = false): void {
    this.loading = false
    this.refreshing = false
    this.loadingMore = false
    if (append) this.appendError = message
    else this.error = message
  }

  async refresh(): Promise<void> {
    this.refreshing = true
    this.error = ''
    this.appendError = ''
    await this.reload()
  }

  async loadMore(): Promise<void> {
    if (this.loading || this.loadingMore || this.endOfPagination) return
    this.loadingMore = true
    try {
      const batch = await UserContribRepository.batch(this.languageCode, this.userName, this.excluded, this.continuation)
      this.continuation = batch.next
      this.rows = this.rows.concat(batch.rows)
      this.endOfPagination = !batch.next
      this.loadingMore = false
    } catch (error) { this.setError(String(error), true) }
  }

  async applyFilters(languageCode: string, excludedFilterCount: number): Promise<void> {
    this.languageCode = languageCode
    this.excludedFilterCount = excludedFilterCount
    await this.readFilters()
    await this.refresh()
  }

  beginSearch(): void { this.searchActive = true }

  endSearch(): void {
    this.searchActive = false
    this.currentQuery = ''
  }

  visibleRows(): UserContribRow[] {
    const query = this.currentQuery.toLowerCase()
    if (!query) return this.rows
    return this.rows.filter((row: UserContribRow) =>
      row.title.toLowerCase().includes(query) || row.comment.toLowerCase().includes(query))
  }
}
