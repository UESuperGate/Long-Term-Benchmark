import { i18n } from '@kit.LocalizationKit'
import { RecentSearch, SearchArgs, LanguageSelection } from '../model/SearchPage/SearchTypes'
import { SemanticSearchState, WikiSearchResult } from '../../configuration/components/SemanticSearchResultsScreen/SemanticSearchResultsScreenModels'
import { CollectionStore } from '../../collection/model/CollectionStore'

// TODO(data-layer) Replace session data with RecentSearchDao and application preferences.
let historyRows: RecentSearch[] = []
let firstUse = true
let selected = 0

@ObservedV2
export class SearchPageViewModel {
  @Trace query: string = ''
  @Trace recent: RecentSearch[] = historyRows
  @Trace languages: string[] = [i18n.System.getSystemLanguage().split('-')[0]]
  @Trace index: number = 0
  @Trace places: boolean = false
  @Trace loading: boolean = false
  @Trace error: string = ''
  @Trace rows: WikiSearchResult[] = []
  @Trace counts: number[] = []
  @Trace semanticEnabled: boolean = false
  @Trace semanticFirst: boolean = firstUse
  @Trace semantic: SemanticSearchState = { languageCode: '', loadingType: 'Loading', items: [] }
  @Trace snackbar: boolean = false
  args: SearchArgs = {}
  languagesChanged: boolean = false
  feedbackShown: boolean = false
  private searchTimer: number = -1
  private semanticTimer: number = -1
  private messageTimer: number = -1
  private initial: string = ''

  init(args: SearchArgs): void {
    this.args = args
    try { this.recent = JSON.parse(CollectionStore.getString('recentSearches', '[]')) as RecentSearch[] }
    catch (_) { this.recent = [] }
    this.places = args.invokeSource?.toUpperCase() === 'PLACES'
    if (args.languages?.length) this.languages = args.languages
    this.initial = this.languages.join(',')
    this.index = selected < this.languages.length ? selected : 0
    this.semanticEnabled = !this.places && !!args.semanticEnabled
    this.search(args.query ?? '')
  }

  language(): string {
    return this.languages[this.index]
  }

  select(index: number, codes?: string[]): void {
    if (codes?.length) this.languages = codes
    this.languagesChanged = this.languages.join(',') !== this.initial
    this.index = index >= 0 && index < this.languages.length ? index : 0
    selected = this.index
    this.search(this.query)
  }

  returned(data: LanguageSelection): void {
    this.select(data.activityResultLangPositionData ?? data.languages?.indexOf(this.language()) ?? this.index, data.languages)
  }

  // TODO(data-layer) SiteInfo namespaces for the selected language.
  namespaces(): string[] {
    switch (this.language()) {
      case 'zh': return ['用户:', '主题:', '帮助:', '维基百科:', '模板:']
      case 'fr': return ['Utilisateur:', 'Portail:', 'Aide:', 'Wikipédia:', 'Modèle:']
      case 'ja': return ['利用者:', 'Portal:', 'Help:', 'Wikipedia:', 'Template:']
      case 'ar': return ['مستخدم:', 'بوابة:', 'مساعدة:', 'ويكيبيديا:', 'قالب:']
      default: return ['User:', 'Portal:', 'Help:', 'Wikipedia:', 'Template:']
    }
  }

  remember(): void {
    const term = this.query.trim()
    if (!term) return
    const row: RecentSearch = { text: term, timestamp: Date.now() }
    this.recent = [row, ...this.recent.filter((item: RecentSearch) => item.text !== term)]
    historyRows = this.recent
    CollectionStore.setString('recentSearches', JSON.stringify(this.recent))
  }

  remove(text?: string): void {
    this.recent = text ? this.recent.filter((item: RecentSearch) => item.text !== text) : []
    historyRows = this.recent
    CollectionStore.setString('recentSearches', JSON.stringify(this.recent))
  }

  search(text: string, retry: boolean = false): void {
    clearTimeout(this.searchTimer)
    this.query = text
    this.error = ''
    this.rows = []
    const term = text.trim()
    this.loading = term.length > 0
    if (!this.loading) return
    // TODO(data-layer) Replace injected fixtures and query echo with paged search.
    const delay = ['PLACES', 'VOICE', 'INTENT_SHARE', 'INTENT_PROCESS_TEXT'].includes(this.args.invokeSource ?? '') ? 500 : 0
    this.searchTimer = setTimeout(() => {
      this.loading = false
      this.error = retry ? '' : this.args.searchError ?? ''
      const result: WikiSearchResult = { type: 'PREFIX', pageTitle: { wikiSite: this.language(), text: term } }
      this.rows = this.args.results ?? [result]
      this.counts = this.languages.map((code: string, i: number) => this.args.counts?.[i] ?? 0)
    }, 200 + delay)
  }

  disableSemantic(): void {
    this.semanticEnabled = false
    this.snackbar = true
    clearTimeout(this.messageTimer)
    this.messageTimer = setTimeout(() => { this.snackbar = false }, 3500)
  }

  openSemantic(retry: boolean = false): void {
    firstUse = false
    this.semanticFirst = false
    const code = this.language()
    this.closeSemantic()
    this.semantic = { languageCode: code, loadingType: 'Loading', items: [] }
    // TODO(data-layer) Load semantic matches, feedback eligibility and search id.
    this.semanticTimer = setTimeout(() => {
      const items = this.args.semanticResults ?? this.rows
      const error = retry ? undefined : this.args.semanticError
      const mode = error ? 'Error' : items.length ? 'Success' : 'Empty'
      this.semantic = { languageCode: code, loadingType: mode, items: items, error: error }
      if (mode === 'Success' && !this.feedbackShown) {
        this.semanticTimer = setTimeout(() => {
          this.feedbackShown = true
          this.semantic = { languageCode: code, loadingType: mode, items: items, feedbackVisible: true }
        }, 3000)
      }
    }, 200)
  }

  closeSemantic(): void {
    clearTimeout(this.semanticTimer)
  }

  dispose(): void {
    this.closeSemantic()
    clearTimeout(this.searchTimer)
    clearTimeout(this.messageTimer)
  }
}
