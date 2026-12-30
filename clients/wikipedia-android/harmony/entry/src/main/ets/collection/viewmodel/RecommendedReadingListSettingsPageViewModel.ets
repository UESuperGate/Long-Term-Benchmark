import { ListArticle } from '../model/ReadingListPage/ReadingState'
import { DiscoverFrequency, DiscoverResetStatus, DiscoverSource } from '../model/RecommendedReadingListSettingsPage/SettingsState'
import { CollectionStore } from '../model/CollectionStore'

interface DataFields { wikiSite: string, text: string, displayText?: string }


@ObservedV2
export class RecommendedReadingListSettingsPageViewModel {
  @Trace enabled: boolean = false
  @Trace articleNumber: number = 5
  @Trace articleNumberText: string = ''
  @Trace frequency: DiscoverFrequency = 'WEEKLY'
  @Trace frequencyVisible: boolean = true
  @Trace source: DiscoverSource = 'INTERESTS'
  @Trace notificationsEnabled: boolean = false
  @Trace resetStatus: DiscoverResetStatus = 'idle'
  @Trace resetError: string = ''
  @Trace showDisableDialog: boolean = false
  @Trace showNotificationDialog: boolean = false
  @Trace showFrequencyDialog: boolean = false
  @Trace showSourceUndo: boolean = false

  previousSource: DiscoverSource = 'INTERESTS'

  initialize(): void {
    this.enabled = CollectionStore.getBoolean('recommendedReadingListEnabled')
    this.articleNumber = CollectionStore.getNumber('recommendedReadingListArticlesNumber', 5)
    this.frequency = CollectionStore.getString('recommendedReadingListUpdateFrequency', 'WEEKLY') as DiscoverFrequency
    this.source = CollectionStore.getString('recommendedReadingListSource', 'INTERESTS') as DiscoverSource
    this.notificationsEnabled = CollectionStore.getBoolean('recommendedReadingListNotificationEnabled')
  }

  toggleDiscover(enabled: boolean): void {
    this.enabled = enabled
    if (!enabled) {
      this.notificationsEnabled = false
    }
    CollectionStore.setBoolean('recommendedReadingListEnabled', enabled)
    if (!enabled) CollectionStore.setBoolean('recommendedReadingListNotificationEnabled', false)
  }

  changeArticleNumber(input: string): void {
    if (input === '') {
      this.articleNumberText = ''
      this.articleNumber = 1
      return
    }
    const parsed: number = Number(input)
    if (!Number.isInteger(parsed)) {
      return
    }
    const next: number = Math.min(20, Math.max(1, parsed))
    this.articleNumber = next
    this.articleNumberText = next.toString()
    CollectionStore.setNumber('recommendedReadingListArticlesNumber', next)
    CollectionStore.setBoolean('recommendedReadingListReset', true)
  }

  changeFrequency(frequency: DiscoverFrequency): void {
    this.frequency = frequency
    this.showFrequencyDialog = false
    CollectionStore.setString('recommendedReadingListUpdateFrequency', frequency)
  }

  toggleNotification(enabled: boolean): void {
    this.notificationsEnabled = enabled
    CollectionStore.setBoolean('recommendedReadingListNotificationEnabled', enabled)
  }

  updateSource(source: DiscoverSource): void {
    if (source !== this.source) {
      this.previousSource = this.source
      this.source = source
      this.showSourceUndo = true
      CollectionStore.setString('recommendedReadingListSource', source)
      CollectionStore.setBoolean('recommendedReadingListReset', true)
      CollectionStore.setString('recommendedReadingListTitlesWithOffset', '[]')
    }
  }

  undoSource(): void {
    this.source = this.previousSource
    this.showSourceUndo = false
    CollectionStore.setString('recommendedReadingListSource', this.source)
    CollectionStore.setBoolean('recommendedReadingListReset', true)
  }

  generate(): void {
    this.resetStatus = 'loading'
    try {
      if (CollectionStore.getBoolean('recommendedReadingListReset')) {
        const source = this.source
        const articles = CollectionStore.readArticles()
        const candidates = source === 'INTERESTS' ? CollectionStore.getString('recommendedReadingListInterests', '[]') : '[]'
        const interests = JSON.parse(candidates) as Array<DataFields>
        const titles = source === 'INTERESTS' ? interests.map(item => {
          const row = new ListArticle()
          row.lang = item.wikiSite
          row.wiki = item.wikiSite
          row.apiTitle = item.text
          row.displayTitle = item.displayText ?? item.text
          return row
        }) :
          articles.filter(item => item.listId !== -2)
        const generated = titles.slice(0, this.articleNumber).map((item, index): ListArticle => ({ wiki: item.wiki, displayTitle: item.displayTitle, apiTitle: item.apiTitle, description: item.description, thumbUrl: item.thumbUrl, lang: item.lang,
          listId: -2, id: Date.now() + index, mtime: Date.now(), atime: Date.now(),
          offline: 0, status: 0, sizeBytes: 0, progress: 0, namespace: 0, revId: 0, remoteId: 0,
          read: false, unavailable: false } as ListArticle))
        CollectionStore.writeArticles([...articles.filter(item => item.listId !== -2), ...generated])
        CollectionStore.setBoolean('recommendedReadingListReset', false)
      }
      this.resetStatus = 'success'
    } catch (error) {
      this.resetError = String(error)
      this.resetStatus = 'error'
    }
  }

  retry(): void {
    this.resetError = ''
    this.generate()
  }
}
