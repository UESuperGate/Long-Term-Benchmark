import { TalkTopicRow } from '../model/TalkTopicsPage/TalkTopicRow'
import { TalkApi, TalkThread } from '../model/TalkApi'
import { TalkLocalStore } from '../model/TalkLocalStore'

@ObservedV2
export class TalkTopicsPageViewModel {
  @Trace languageCode: string = 'en'
  @Trace title: string = ''
  @Trace namespace: string = ''
  @Trace isUserTalk: boolean = false
  @Trace invokeSource: string = ''
  @Trace query: string = ''
  @Trace searching: boolean = false
  @Trace sortMode: number = 0
  @Trace loading: boolean = true
  @Trace error: string = ''
  @Trace isWatched: boolean = false
  @Trace hasWatchlistExpiry: boolean = false
  @Trace loggedIn: boolean = false
  @Trace unreadCount: number = 0
  @Trace rows: TalkTopicRow[] = []
  @Trace visibleRows: TalkTopicRow[] = []
  @Trace leadImage: string = ''
  @Trace pageUri: string = ''
  @Trace goToTopic: boolean = false
  @Trace targetFragment: string = ''
  private source: TalkTopicRow[] = []
  private api: TalkApi = new TalkApi()
  private localStore?: TalkLocalStore

  setStore(store: TalkLocalStore): void { this.localStore = store }
  private prefixedTitle(): string { return this.title.includes(':') ? this.title : `${this.namespace}:${this.title}` }

  configure(title: string, namespace: string, invokeSource: string, fragment: string,
    leadImage: string, pageUri: string): void {
    this.title = title
    this.namespace = namespace || 'Talk'
    this.isUserTalk = this.namespace.toLowerCase().includes('user talk')
    this.invokeSource = invokeSource
    this.targetFragment = fragment
    this.goToTopic = fragment.length > 0
    this.leadImage = leadImage
    this.pageUri = pageUri
    this.api = new TalkApi(pageUri.match(/^https?:\/\/([^.]+)/)?.[1] || 'en')
    this.reload()
  }

  async reload(): Promise<void> {
    this.loading = true
    this.error = ''
    try {
      if (this.localStore) this.sortMode = await this.localStore.getNumber('talkTopicsSortMode', 0)
      const threads = await this.api.pageThreads(this.prefixedTitle())
      const rows = threads.map((thread: TalkThread) => this.toRow(thread))
      const store = this.localStore
      if (store) {
        await Promise.all(rows.map(async (row: TalkTopicRow): Promise<void> => {
          const readAt = await store.getNumber(`talkSeen:${row.id}`, 0)
          row.seen = readAt > 0 && readAt >= row.updatedAt
        }))
      }
      this.setThreads(rows)
    } catch (error) { this.setError((error as Error).message) }
  }

  private toRow(thread: TalkThread): TalkTopicRow {
    const row = new TalkTopicRow()
    row.id = thread.id || ''
    row.name = thread.name || ''
    row.title = thread.heading?.html || thread.html || ''
    row.author = thread.author || ''
    row.publishedAt = Date.parse(thread.timestamp || '') || 0
    row.updatedAt = row.publishedAt
    row.replyCount = (thread.replies || []).length
    row.lastComment = thread.replies?.[row.replyCount - 1]?.html || ''
    row.otherContent = thread.html || ''
    return row
  }

  setThreads(items: TalkTopicRow[]): void {
    this.source = items
    this.loading = false
    this.error = ''
    this.applyFilterAndSort()
  }

  setError(message: string, missing: boolean = false): void {
    this.loading = false
    if (missing) {
      this.source = []
      this.error = ''
      this.applyFilterAndSort()
    } else {
      this.error = message
    }
  }

  setQuery(value: string): void {
    this.query = value
    this.applyFilterAndSort()
  }

  setSort(mode: number): void {
    this.sortMode = mode
    if (this.localStore) this.localStore.setNumber('talkTopicsSortMode', mode)
    this.applyFilterAndSort()
  }

  private applyFilterAndSort(): void {
    const term = this.query.toLowerCase()
    const items = this.source.filter((item: TalkTopicRow) => !item.headerTemplate || item.otherContent.length > 0)
      .filter((item: TalkTopicRow) => [item.title, item.otherContent, item.author, item.lastComment]
        .some((field: string) => field.toLowerCase().includes(term)))
    items.sort((left: TalkTopicRow, right: TalkTopicRow) => {
      if (left.headerTemplate !== right.headerTemplate) {
        return left.headerTemplate ? -1 : 1
      }
      switch (this.sortMode) {
        case 0: return right.publishedAt - left.publishedAt
        case 1: return left.publishedAt - right.publishedAt
        case 2: return right.title.localeCompare(left.title)
        case 3: return left.title.localeCompare(right.title)
        case 4: return right.updatedAt - left.updatedAt
        default: return left.updatedAt - right.updatedAt
      }
    })
    this.visibleRows = items
  }

  toggleSeen(item: TalkTopicRow, force: boolean = false): void {
    item.seen = force || !item.seen
    if (this.localStore) this.localStore.setNumber(`talkSeen:${item.id}`, item.seen ? item.updatedAt : 0)
    this.visibleRows = [...this.visibleRows]
  }

  toggleSubscribed(item: TalkTopicRow): void {
    this.api.setSubscription(this.prefixedTitle(), item.name, !item.subscribed).then((value: boolean) => {
      item.subscribed = value
      this.visibleRows = [...this.visibleRows]
    }).catch((error: Error) => { this.error = error.message })
  }

  async toggleWatched(expiry: string = 'never'): Promise<void> {
    try { this.isWatched = await this.api.watch(this.prefixedTitle(), this.isWatched, expiry) }
    catch (error) { this.error = (error as Error).message }
  }
}
