import { ListArticle, ReadingArgs, pageTitle } from '../model/ReadingListPage/ReadingState'
import { WikiReadingList } from '../../configuration/components/ReadingListItemView/ReadingListItemViewModels'
import { CollectionStore } from '../model/CollectionStore'

function normalized(text: string): string {
  return text.normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLowerCase()
}

@ObservedV2
export class ReadingListPageViewModel {
  @Trace mode: string = 'DEFAULT'
  @Trace status: string = 'ready'
  @Trace list: WikiReadingList = new WikiReadingList()
  @Trace lists: WikiReadingList[] = []
  @Trace articles: ListArticle[] = []
  @Trace query: string = ''
  @Trace action: string = ''
  @Trace sort: number = 0
  @Trace selected: number[] = []
  @Trace pending: ListArticle[] = []
  @Trace draft: string = ''
  @Trace description: string = ''
  @Trace target: WikiReadingList = new WikiReadingList()
  @Trace notifications: boolean = false
  @Trace dialog: string = ''
  @Trace message: ResourceStr = ''
  @Trace command: string = ''
  private undoArticles: ListArticle[] = []
  private timer: number = -1
  needsWifiConfirmation: boolean = false
  defaultName: string = ''
  external: boolean = false
  transferAction: string = 'move'

  init(args: ReadingArgs, name: string, title: string, description: string): void {
    this.mode = args.readingListMode ?? 'DEFAULT'
    this.defaultName = name
    this.external = args.fromExternal ?? false
    this.status = args.state ?? 'ready'
    this.notifications = args.notifications ?? false
    this.sort = CollectionStore.getNumber('readingListPageSortMode', 0)
    this.needsWifiConfirmation = args.needsWifiConfirmation ?? false
    const list = new WikiReadingList()
    list.id = args.readingListId ?? (this.mode === 'RECOMMENDED' ? -2 : 0)
    list.listTitle = args.readingListTitle || title
    list.description = args.description ?? description
    this.list = list
    const savedLists = CollectionStore.readLists()
    this.lists = (savedLists.length ? savedLists : (args.lists ?? [])).filter(l => l.id !== list.id)
    const savedCurrent = savedLists.find(l => l.id === list.id)
    if (savedCurrent) {
      list.listTitle = savedCurrent.listTitle
      list.description = savedCurrent.description
    }
    if (list.listTitle !== name && !this.lists.some(l => !l.listTitle || l.listTitle === name)) {
      const first = new WikiReadingList()
      first.listTitle = name
      first.id = -1
      this.lists = [first, ...this.lists]
    }
    this.articles = CollectionStore.readArticles()
    if (!this.articles.length) this.articles = args.articles ?? []
    this.update()
    if (this.list.pages.length >= 5000) this.notify($r('app.string.reading_list_article_limit_message', list.listTitle, 5000))
  }

  update(): void {
    const next = new WikiReadingList()
    next.listTitle = this.list.listTitle
    next.id = this.list.id
    next.description = this.list.description
    const pages = this.articles.filter(a => a.listId === next.id)
    next.pages = pages.map(a => pageTitle(a))
    next.offlineCount = pages.filter(a => a.offline === 1 && a.status === 1).length
    next.sizeBytes = pages.reduce((sum: number, a: ListArticle) => sum + (a.offline ? a.sizeBytes : 0), 0)
    this.list = next
    this.lists = [next, ...this.lists.filter(l => l.id !== next.id)].sort((a, b) =>
      a.listTitle === this.defaultName ? -1 : b.listTitle === this.defaultName ? 1 : normalized(a.listTitle).localeCompare(normalized(b.listTitle)))
  }

  persist(): void {
    CollectionStore.writeLists(this.lists)
    CollectionStore.writeArticles(this.articles)
  }

  setSort(value: number): void {
    this.sort = value
    CollectionStore.setNumber('readingListPageSortMode', value)
  }

  matchingLists(): WikiReadingList[] {
    return this.query ? this.lists.filter(l => normalized(l.listTitle).includes(normalized(this.query))) : []
  }

  visible(): ListArticle[] {
    if (this.query) {
      const seen = new Set<string>()
      return this.articles.filter(a => {
        const key = a.lang + ':' + a.apiTitle
        if (seen.has(key) || !normalized(a.displayTitle).includes(normalized(this.query))) return false
        seen.add(key)
        return true
      })
    }
    const order = this.sort
    return this.articles.filter(a => a.listId === this.list.id).sort((a, b) => {
      const diff = order < 2 ? normalized(a.displayTitle).localeCompare(normalized(b.displayTitle)) : a.mtime - b.mtime
      return order % 2 === 0 ? diff : -diff
    })
  }

  containing(page: ListArticle): WikiReadingList[] {
    return this.lists.filter(l => this.articles.some(a => a.listId === l.id && a.apiTitle === page.apiTitle && a.lang === page.lang))
  }

  toggle(id: number): void {
    this.selected = this.selected.includes(id) ? this.selected.filter(n => n !== id) : [...this.selected, id]
    if (!this.selected.length && this.action === 'select') this.closeAction()
  }

  closeAction(): void {
    this.action = ''
    this.query = ''
    this.selected = []
  }

  stage(): void {
    this.pending = this.visible().filter(a => this.selected.includes(a.id))
    this.closeAction()
  }

  notify(message: ResourceStr, command: string = ''): void {
    this.message = message
    this.command = command
    clearTimeout(this.timer)
    this.timer = setTimeout(() => { this.message = '' }, 5000)
  }

  remove(): void {
    if (!this.pending.length) return
    this.undoArticles = this.articles
    this.articles = this.articles.filter(a => !this.pending.some(p => p.id === a.id))
    const count = this.pending.length
    this.notify(count === 1 ? $r('app.string.reading_list_item_deleted_from_list', this.pending[0].displayTitle, this.list.listTitle) :
      $r('app.plural.reading_list_articles_deleted_from_list', count, count, this.list.listTitle), 'undo')
    this.update()
    this.persist()
  }

  undo(): void {
    this.articles = this.undoArticles
    this.update()
    this.persist()
  }

  offline(save: boolean): void {
    this.articles.forEach(a => {
      if (this.pending.some(p => p.lang === a.lang && p.apiTitle === a.apiTitle)) {
        a.offline = save ? 1 : 0
        a.status = save ? 1 : 2
        a.progress = save ? 5 : 0
      }
    })
    this.articles = this.articles.slice()
    this.update()
    this.persist()
    this.notify(save ? $r('app.plural.reading_list_article_offline_message', this.pending.length) :
      $r('app.plural.reading_list_article_not_offline_message', this.pending.length))
  }

  edit(target: WikiReadingList, kind: string): void {
    this.target = target
    this.draft = kind === 'rename' ? target.listTitle : ''
    this.description = kind === 'rename' ? target.description ?? '' : ''
    this.dialog = kind
  }

  duplicate(): boolean {
    return this.lists.some(l => l.listTitle === this.draft.trim() && (this.dialog !== 'rename' || l.id !== this.target.id))
  }

  commit(): void {
    this.target.listTitle = this.draft.trim()
    this.target.description = this.description.trim()
    if (this.dialog === 'create') {
      this.target.id = Date.now()
      this.lists = [...this.lists, this.target]
      this.move(this.target)
    } else {
      this.update()
    }
    this.persist()
    this.dialog = ''
  }

  move(destination: WikiReadingList): void {
    if (destination.pages.length + this.pending.length > 5000) {
      this.notify($r('app.string.reading_list_article_limit_message', destination.listTitle, 5000))
      return
    }
    this.target = destination
    const count = this.pending.length
    if (this.transferAction === 'add') {
      const copies: ListArticle[] = []
      this.pending.forEach(a => {
        if (!this.articles.some(item => item.listId === destination.id && item.wiki === a.wiki &&
          item.lang === a.lang && item.namespace === a.namespace && item.apiTitle === a.apiTitle)) {
          const copy = new ListArticle()
          copy.wiki = a.wiki
          copy.namespace = a.namespace
          copy.displayTitle = a.displayTitle
          copy.apiTitle = a.apiTitle
          copy.description = a.description
          copy.thumbUrl = a.thumbUrl
          copy.lang = a.lang
          copy.mtime = Date.now()
          copy.atime = a.atime
          copy.offline = a.offline
          copy.status = a.status
          copy.sizeBytes = a.sizeBytes
          copy.revId = a.revId
          copy.remoteId = a.remoteId
          copy.progress = a.progress
          copy.id = Date.now() + copies.length
          copy.listId = destination.id
          copies.push(copy)
        }
      })
      this.articles = [...this.articles, ...copies]
      if (!copies.length) this.notify($r('app.string.reading_list_article_already_exists_message'))
    } else if (destination.id !== this.list.id) {
      this.pending.forEach(a => {
        if (this.articles.some(item => item.listId === destination.id && item.apiTitle === a.apiTitle && item.lang === a.lang)) {
          this.articles = this.articles.filter(item => item.id !== a.id)
        } else {
          a.listId = destination.id
        }
      })
      this.articles = this.articles.slice()
    }
    destination.pages = this.articles.filter(a => a.listId === destination.id).map(a => pageTitle(a))
    this.update()
    this.persist()
    this.notify(count === 1 ? $r('app.string.reading_list_article_moved_to_named', this.pending[0].displayTitle, destination.listTitle) :
      $r('app.string.reading_list_articles_moved_to_named', count, destination.listTitle), 'view')
  }
}
