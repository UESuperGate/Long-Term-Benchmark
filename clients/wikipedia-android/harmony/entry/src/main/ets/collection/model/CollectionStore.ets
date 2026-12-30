import { preferences } from '@kit.ArkData'
import { common } from '@kit.AbilityKit'
import { ListArticle } from './ReadingListPage/ReadingState'
import { WikiReadingList } from '../../configuration/components/ReadingListItemView/ReadingListItemViewModels'

export class HistoryEntry {
  timestamp: number = Date.now()
  lang: string = 'en'
  wiki: string = 'en.wikipedia.org'
  apiTitle: string = ''
}

export class CollectionStore {
  private static data: preferences.Preferences | undefined
  private static listeners: Array<() => void> = []

  static subscribe(listener: () => void): () => void {
    CollectionStore.listeners.push(listener)
    return () => { CollectionStore.listeners = CollectionStore.listeners.filter(item => item !== listener) }
  }

  private static changed(): void {
    CollectionStore.listeners.forEach(listener => listener())
  }

  static open(context: common.UIAbilityContext): void {
    if (!CollectionStore.data) {
      CollectionStore.data = preferences.getPreferencesSync(context, { name: 'wikipedia_collection' })
    }
  }

  static getString(key: string, fallback: string = ''): string {
    return (CollectionStore.data?.getSync(key, fallback) as string) ?? fallback
  }

  static setString(key: string, value: string): void {
    const data = CollectionStore.data
    if (!data) return
    data.putSync(key, value)
    data.flushSync()
    CollectionStore.changed()
  }

  static getBoolean(key: string, fallback: boolean = false): boolean {
    return (CollectionStore.data?.getSync(key, fallback) as boolean) ?? fallback
  }

  static setBoolean(key: string, value: boolean): void {
    const data = CollectionStore.data
    if (!data) return
    data.putSync(key, value)
    data.flushSync()
    CollectionStore.changed()
  }

  static getNumber(key: string, fallback: number): number {
    return (CollectionStore.data?.getSync(key, fallback) as number) ?? fallback
  }

  static setNumber(key: string, value: number): void {
    const data = CollectionStore.data
    if (!data) return
    data.putSync(key, value)
    data.flushSync()
    CollectionStore.changed()
  }

  static readArticles(): ListArticle[] {
    const raw = CollectionStore.getString('readingListPages', '[]')
    try { return JSON.parse(raw) as ListArticle[] } catch (_) { return [] }
  }

  static writeArticles(articles: ListArticle[]): void {
    CollectionStore.setString('readingListPages', JSON.stringify(articles))
  }

  static hasArticle(title: string, lang: string): boolean {
    return CollectionStore.readArticles().some((article: ListArticle) =>
      article.apiTitle === title && article.lang === lang)
  }

  static toggleDefaultArticle(title: string, lang: string, description: string = '', thumbUrl: string = ''): boolean {
    const articles = CollectionStore.readArticles()
    const existing = articles.find((article: ListArticle) => article.apiTitle === title && article.lang === lang && article.listId === 0)
    if (existing) {
      CollectionStore.writeArticles(articles.filter((article: ListArticle) => article !== existing))
      return false
    }
    if (articles.filter((article: ListArticle) => article.listId === 0).length >= 5000) return false
    const added = new ListArticle()
    added.id = Math.max(Date.now(), ...articles.map((article: ListArticle) => article.id + 1))
    added.listId = 0
    added.apiTitle = title
    added.displayTitle = title
    added.lang = lang
    added.wiki = `${lang}.wikipedia.org`
    added.description = description
    added.thumbUrl = thumbUrl
    CollectionStore.writeArticles([...articles, added])
    return true
  }

  static addArticle(title: string, lang: string, listId: number): boolean {
    if (listId < 0) return false
    const articles = CollectionStore.readArticles()
    if (articles.some((article: ListArticle) => article.apiTitle === title && article.lang === lang && article.listId === listId)) return false
    if (articles.filter((article: ListArticle) => article.listId === listId).length >= 5000) return false
    const added = new ListArticle()
    added.id = Math.max(Date.now(), ...articles.map((article: ListArticle) => article.id + 1))
    added.listId = listId
    added.apiTitle = title
    added.displayTitle = title
    added.lang = lang
    added.wiki = `${lang}.wikipedia.org`
    CollectionStore.writeArticles([...articles, added])
    return true
  }

  static toggleListArticle(title: string, lang: string, listId: number): boolean {
    const articles = CollectionStore.readArticles()
    const existing = articles.find((article: ListArticle) => article.apiTitle === title && article.lang === lang && article.listId === listId)
    if (existing) {
      CollectionStore.writeArticles(articles.filter((article: ListArticle) => article !== existing))
      return false
    }
    return CollectionStore.addArticle(title, lang, listId)
  }

  static removeArticleEverywhere(title: string, lang: string): void {
    CollectionStore.writeArticles(CollectionStore.readArticles().filter((article: ListArticle) =>
      article.apiTitle !== title || article.lang !== lang))
  }

  static createList(title: string, description: string = ''): WikiReadingList | undefined {
    const lists = CollectionStore.readLists()
    if (lists.length >= 100 || lists.some((list: WikiReadingList) => list.listTitle === title)) return undefined
    const list = new WikiReadingList()
    list.id = Math.max(Date.now(), ...lists.map((item: WikiReadingList) => item.id + 1))
    list.listTitle = title
    list.description = description
    CollectionStore.writeLists([...lists, list])
    return list
  }

  static renameList(previous: string, next: string): void {
    const lists = CollectionStore.readLists()
    const list = lists.find((item: WikiReadingList) => item.listTitle === previous)
    if (!list || lists.some((item: WikiReadingList) => item.listTitle === next)) return
    list.listTitle = next
    CollectionStore.writeLists(lists)
  }

  static removeLists(titles: string[]): void {
    const lists = CollectionStore.readLists()
    const removed = lists.filter((item: WikiReadingList) => titles.includes(item.listTitle)).map((item: WikiReadingList) => item.id)
    CollectionStore.writeLists(lists.filter((item: WikiReadingList) => !removed.includes(item.id)))
    CollectionStore.writeArticles(CollectionStore.readArticles().filter((article: ListArticle) => !removed.includes(article.listId)))
  }

  static readHistory(): HistoryEntry[] {
    try { return JSON.parse(CollectionStore.getString('historyEntries', '[]')) as HistoryEntry[] }
    catch (_) { return [] }
  }

  static recordHistory(title: string, lang: string): void {
    if (!title) return
    const entry = new HistoryEntry()
    entry.apiTitle = title
    entry.lang = lang
    entry.wiki = `${lang}.wikipedia.org`
    const next = [entry, ...CollectionStore.readHistory()].slice(0, 10000)
    CollectionStore.setString('historyEntries', JSON.stringify(next))
    CollectionStore.setNumber('historyEntryCount', next.length)
  }

  static removeHistory(titles: string[]): void {
    const next = CollectionStore.readHistory().filter((item: HistoryEntry) => !titles.includes(item.apiTitle))
    CollectionStore.setString('historyEntries', JSON.stringify(next))
    CollectionStore.setNumber('historyEntryCount', next.length)
  }

  static restoreHistory(entries: HistoryEntry[]): void {
    CollectionStore.setString('historyEntries', JSON.stringify(entries))
    CollectionStore.setNumber('historyEntryCount', entries.length)
  }

  static readLists(): WikiReadingList[] {
    const raw = CollectionStore.getString('readingLists', '[]')
    try { return JSON.parse(raw) as WikiReadingList[] } catch (_) { return [] }
  }

  static writeLists(lists: WikiReadingList[]): void {
    CollectionStore.setString('readingLists', JSON.stringify(lists))
  }
}
