import { common } from '@kit.AbilityKit'
import { preferences } from '@kit.ArkData'
import { MediaWikiService } from '../../shared/MediaWikiService'
import { WikiSite } from '../../shared/WikiSite'
import { TemplateItem, TemplateParameter } from '../model/TemplatesSearchPage/TemplateItem'

interface QueryFields { pages?: SearchPage[] }
interface ContinueFields { gsroffset?: number }


interface SearchPage { title?: string; description?: string; index?: number; displaytitle?: string }
interface SearchResponse { query?: QueryFields; continue?: ContinueFields }
interface DataParam { label?: string; description?: string; required?: boolean; suggested?: boolean;
  deprecated?: string | boolean; suggestedvalues?: string[] }
interface TemplateData { description?: string; notemplatedata?: boolean; params?: Record<string, DataParam> }
interface DataResponse { pages?: Record<string, TemplateData> }
interface RecentTemplate { title: string; authority: string }

@ObservedV2
export class TemplatesSearchPageViewModel {
  @Trace query: string = ''
  @Trace results: TemplateItem[] = []
  @Trace loading: boolean = false
  @Trace error: boolean = false
  @Trace showingTemplate: boolean = false
  @Trace selected?: TemplateItem = undefined
  @Trace templateDescription: string = ''
  @Trace missingData: boolean = false
  @Trace params: TemplateParameter[] = []
  @Trace hasMore: boolean = false
  private offset: number = 0
  private generation: number = 0
  private site: WikiSite = new WikiSite('en')
  private store?: preferences.Preferences

  initialize(site: string, context: common.UIAbilityContext): void {
    this.site = site.includes('://') ? WikiSite.fromUrl(site) :
      site.includes('.') ? new WikiSite(site.split('.')[0], site) : new WikiSite(site || 'en')
    this.store = preferences.getPreferencesSync(context, { name: 'org.wikipedia.alpha_preferences' })
    this.setQuery('')
  }

  private recent(): TemplateItem[] {
    try {
      const raw = this.store?.getSync('preference_key_recent_used_templates', '[]') as string
      const entries = JSON.parse(raw) as RecentTemplate[]
      return entries.filter((item: RecentTemplate) => item.authority === this.site.authority)
        .map((item: RecentTemplate): TemplateItem => ({ title: item.title,
          displayTitle: item.title.replace(/^[^:]+:/, ''), description: '', uri: this.site.pageUrl(item.title) }))
    } catch (_) { return [] }
  }

  remember(): void {
    if (!this.selected || !this.store) return
    let entries: RecentTemplate[] = []
    try { entries = JSON.parse(this.store.getSync('preference_key_recent_used_templates', '[]') as string) as RecentTemplate[] }
    catch (_) { entries = [] }
    const current: RecentTemplate = { title: this.selected.title, authority: this.site.authority }
    const merged = [current, ...entries.filter((item: RecentTemplate) =>
      item.title !== current.title || item.authority !== current.authority)]
    this.store.putSync('preference_key_recent_used_templates', JSON.stringify(merged.length < 100 ? merged : [current]))
    this.store.flush().catch((failure: Error) => console.error(`Saving recent templates: ${failure}`))
  }

  setQuery(value: string): void {
    this.query = value.trim()
    this.loading = false
    this.results = []
    this.offset = 0
    this.hasMore = false
    this.error = false
    this.generation++
    if (!this.query) { this.loading = false; this.results = this.recent(); return }
    void this.loadMore()
  }

  async loadMore(): Promise<void> {
    if (this.loading || !this.query || (this.results.length > 0 && !this.hasMore)) return
    const generation = this.generation
    this.loading = true
    try {
      const params = new Map<string, string>()
      params.set('action', 'query')
      params.set('converttitles', '')
      params.set('prop', 'description|info')
      params.set('generator', 'search')
      params.set('gsrnamespace', '0')
      params.set('gsrwhat', 'text')
      params.set('inprop', 'varianttitles|displaytitle')
      params.set('gsrinfo', '')
      params.set('gsrprop', 'redirecttitle')
      params.set('gsrsearch', `Template:${this.query}*`)
      params.set('gsrlimit', '10')
      if (this.offset > 0) params.set('gsroffset', this.offset.toString())
      const body = JSON.parse((await new MediaWikiService(this.site).query(params)).body) as SearchResponse
      if (generation !== this.generation) return
      const exact = `Template:${this.query}`.toLowerCase()
      const pages = (body.query?.pages ?? []).sort((a: SearchPage, b: SearchPage) =>
        Number((b.title ?? '').toLowerCase() === exact) - Number((a.title ?? '').toLowerCase() === exact) ||
          (a.index ?? 0) - (b.index ?? 0))
      this.results = this.results.concat(pages.map((page: SearchPage): TemplateItem => ({
        title: page.title ?? '', displayTitle: (page.displaytitle ?? page.title ?? '').replace(/^[^:]+:/, ''),
        description: page.description ?? '', uri: this.site.pageUrl(page.title ?? '') })))
      this.offset = body.continue?.gsroffset ?? 0
      this.hasMore = this.offset > 0
    } catch (failure) {
      if (generation === this.generation) this.error = true
      console.error(`Template search failed: ${failure}`)
    } finally {
      if (generation === this.generation) {
        this.loading = false
        if (!this.error && this.hasMore && this.results.length === 0) void this.loadMore()
      }
    }
  }

  async select(item: TemplateItem): Promise<void> {
    this.selected = item
    this.loading = true
    try {
      const params = new Map<string, string>()
      params.set('action', 'templatedata')
      params.set('includeMissingTitles', '')
      params.set('converttitles', '')
      params.set('lang', this.site.languageCode)
      params.set('titles', item.title)
      const body = JSON.parse((await new MediaWikiService(this.site).query(params)).body) as DataResponse
      const data = Object.values(body.pages ?? {})[0]
      if (!data) throw new Error('No template data')
      const fields: TemplateParameter[] = []
      Object.keys(data.params ?? {} as Record<string, DataParam>).forEach((key: string) => {
        const param = data.params?.[key]
        if (!param || (param.deprecated !== undefined && param.deprecated !== false && param.deprecated !== 'false')) return
        fields.push({ key: key, label: param.label || key, description: param.description ?? '',
          required: !!param.required, suggested: !!param.suggested, isDeprecated: false,
          suggestedValue: param.suggestedvalues?.[0] ?? '', value: '' })
      })
      this.showTemplateData(data.description ?? '', !!data.notemplatedata, fields)
      this.showingTemplate = true
      this.error = false
    } catch (failure) {
      this.error = true
      this.showingTemplate = false
      console.error(`Template data failed: ${failure}`)
    } finally { this.loading = false }
  }

  showTemplateData(description: string, missing: boolean, params: TemplateParameter[]): void {
    this.templateDescription = description
    this.missingData = missing
    this.params = params.filter((param: TemplateParameter) => !param.isDeprecated)
  }
  changeParam(key: string, value: string): void {
    this.params = this.params.map((param: TemplateParameter) => param.key === key ? { key: param.key, label: param.label, description: param.description, required: param.required, suggested: param.suggested, isDeprecated: param.isDeprecated, suggestedValue: param.suggestedValue, value: value } as TemplateParameter : param)
  }
  canInsert(): boolean {
    return this.selected !== undefined && this.params.every((param: TemplateParameter) =>
      !param.required || param.value.trim().length > 0)
  }
  wikiText(): string {
    const title = this.selected?.displayTitle || ''
    let result = '{{' + title
    this.params.forEach((param: TemplateParameter) => {
      const value = param.value.trim()
      if (value.length > 0) result += '|' + (/^\d+$/.test(param.key) ? '' : param.key + '=') + value
    })
    return result + '}}'
  }
  back(): boolean {
    if (this.showingTemplate) { this.showingTemplate = false; return true }
    return false
  }
}
