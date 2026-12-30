import { Notice, NoticeFilters, NoticeLink } from '../model/NotificationPage/Notice'
import { NotificationRepository } from '../model/NotificationPage/NotificationRepository'
import { CommunityPreferences } from '../../shared/CommunityPreferences'
import { wikipediaLanguages } from '../../configuration/viewmodel/WikipediaLanguagesPageViewModel'
import { common } from '@kit.AbilityKit'

@ObservedV2
export class NotificationPageViewModel {
  @Trace loading: boolean = true
  @Trace refreshing: boolean = false
  @Trace error: string = ''
  @Trace tab: number = 0
  @Trace search: boolean = false
  @Trace query: string = ''
  @Trace filtered: Notice[] = []
  @Trace count: number = 0
  @Trace mentions: number = 0
  @Trace excluded: number = 0
  @Trace selection: Notice[] = []
  @Trace checkedAll: boolean = false
  @Trace undoItems: Notice[] = []
  @Trace undoUnread: boolean = false
  private timer: number = -1
  private items: Notice[] = []
  private context?: common.Context
  private continuation: string = ''
  filters: NoticeFilters = new NoticeFilters()
  online: boolean = true
  async load(refresh: boolean = false, context?: common.Context): Promise<void> {
    if (context) this.context = context
    if (!this.context) return
    if (refresh) {
      this.finishMode()
      this.refreshing = true
      this.continuation = ''
    }
    this.loading = true
    try {
      this.filters.notificationExcludedTypeCodes = await CommunityPreferences.strings(this.context,
        'filterNotificationExcludedTypeCodes', [])
      this.filters.notificationExcludedWikiCodes = await CommunityPreferences.strings(this.context,
        'filterNotificationExcludedWikiCodes', [])
      this.filters.hideReadNotifications = await CommunityPreferences.boolean(this.context, 'hideReadNotifications')
      const language = (await CommunityPreferences.languages(this.context, wikipediaLanguages.codes))[0] ?? 'en'
      if (this.online) {
        const result = await NotificationRepository.fetch(this.context, language)
        this.items = result.items
        this.continuation = result.next
      } else this.items = await NotificationRepository.cached(this.context)
      this.loading = false
      this.refreshing = false
      this.applyFilters()
    } catch (error) { this.loading = false; this.refreshing = false; this.error = String(error) }
  }

  dispose(): void {
    clearTimeout(this.timer)
  }

  async more(): Promise<void> {
    if (this.continuation && this.context) {
      try {
      const language = (await CommunityPreferences.languages(this.context, wikipediaLanguages.codes))[0] ?? 'en'
      const result = await NotificationRepository.fetch(this.context, language, this.continuation)
      this.items = result.items
      this.continuation = result.next
      this.applyFilters()
      } catch (error) { this.error = String(error) }
    }
  }

  applyFilters(): void {
    const prefs = this.filters
    this.excluded = prefs.notificationExcludedTypeCodes.length + prefs.notificationExcludedWikiCodes.length
    const query = this.query.trim().toLowerCase()
    const matched = this.items.filter((n: Notice) =>
      (!prefs.hideReadNotifications || n.unread) &&
      !prefs.notificationExcludedTypeCodes.some((code: string) => n.category.startsWith(code)) &&
      !prefs.notificationExcludedWikiCodes.includes(n.wiki) &&
      [n.source, n.header, n.body, n.secondary[0]?.label ?? ''].some((s: string) => s.toLowerCase().includes(query)))
    this.count = matched.filter((n: Notice) => n.unread).length
    this.mentions = matched.filter((n: Notice) => n.unread && n.kind().mentions()).length
    this.filtered = matched.filter((n: Notice) => this.tab === 0 || n.kind().mentions())
  }

  async reloadLocal(): Promise<void> {
    if (this.context) this.items = await NotificationRepository.cached(this.context)
    this.applyFilters()
  }

  updateQuery(value: string): void {
    this.query = value
    this.applyFilters()
  }

  finishMode(): boolean {
    if (!this.search && !this.selection.length) {
      return false
    }
    this.selection = []
    this.checkedAll = false
    this.search = false
    this.updateQuery('')
    return true
  }

  toggle(n: Notice): void {
    this.checkedAll = false
    this.selection = this.filtered.filter((i: Notice) => i === n ? !this.selection.includes(i) : this.selection.includes(i))
  }

  selectAll(): void {
    this.checkedAll = !this.checkedAll
    this.selection = this.checkedAll ? this.filtered.slice() : []
  }

  async mark(items: Notice[], unread: boolean, notify: boolean = true): Promise<void> {
    if (this.online) {
      if (!this.context) return
      try {
        const language = (await CommunityPreferences.languages(this.context, wikipediaLanguages.codes))[0] ?? 'en'
        await NotificationRepository.mark(this.context, language, items, unread)
      }
      catch (error) { this.error = String(error); return }
      items.forEach((n: Notice) => { n.unread = unread })
      if (notify) {
        this.undoItems = items.slice()
        this.undoUnread = unread
        clearTimeout(this.timer)
        this.timer = setTimeout(() => { this.undoItems = [] }, 2750)
      }
    }
    this.finishMode()
    this.applyFilters()
  }

  segments(value: string): string[] {
    const key = this.query.trim().toLowerCase()
    const parts: string[] = []
    let rest = value
    let pos = key ? rest.toLowerCase().indexOf(key) : -1
    while (pos >= 0) {
      parts.push(rest.slice(0, pos), rest.slice(pos, pos + key.length))
      rest = rest.slice(pos + key.length)
      pos = rest.toLowerCase().indexOf(key)
    }
    parts.push(rest)
    return parts
  }
}
