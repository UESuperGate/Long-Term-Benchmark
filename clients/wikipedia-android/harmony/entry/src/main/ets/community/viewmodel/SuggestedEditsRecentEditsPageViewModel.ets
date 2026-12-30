import { RecentChange, PatrolFilterResult, HighlightPart } from '../model/SuggestedEditsRecentEditsPage/RecentChange'
import { i18n } from '@kit.LocalizationKit'
import { preferences } from '@kit.ArkData'
import { common } from '@kit.AbilityKit'
import { MediaWikiService } from '../../shared/MediaWikiService'
import { WikiSite } from '../../shared/WikiSite'

interface QueryFieldsTokensFields { csrftoken?: string }
interface QueryFields { tokens?: QueryFieldsTokensFields }


interface ChangeRow {
  revid?: number
  pageid?: number
  title?: string
  user?: string
  anon?: boolean
  timestamp?: string
  parsedcomment?: string
  comment?: string
  tags?: string[]
  sizediff?: number
  oresscores?: ChangeScores | ChangeScores[]
}
interface ChangeScoreValue { true?: number }
interface ChangeScores { damaging?: ChangeScoreValue; goodfaith?: ChangeScoreValue }
interface ChangeUser { name?: string; editcount?: number; registration?: string }
interface ChangesQuery { recentchanges?: ChangeRow[]; users?: ChangeUser[] }
interface ChangesContinuation { rccontinue?: string }
interface ChangesEnvelope { query?: ChangesQuery; continue?: ChangesContinuation }
interface PatrolTokenEnvelope { query?: QueryFields }

@ObservedV2
export class SuggestedEditsRecentEditsPageViewModel {
  @Trace searching: boolean = false
  @Trace query: string = ''
  @Trace filters: number = 0
  @Trace rows: RecentChange[] = []
  @Trace loading: boolean = false
  @Trace appending: boolean = false
  @Trace refreshing: boolean = false
  @Trace error: string = ''
  @Trace appendError: string = ''
  @Trace selected?: RecentChange
  langCode: string = i18n.System.getSystemLanguage().split('-')[0]
  private cache: RecentChange[] = []
  private hasMore: boolean = false
  private context?: common.UIAbilityContext
  private codes: string[] = []
  private continueKey: string = ''
  private requestGeneration: number = 0

  firstVisit(context: common.UIAbilityContext): boolean {
    const prefs = preferences.getPreferencesSync(context, { name: `${context.applicationInfo.name}_preferences` })
    if (prefs.getSync('recentEditsOnboardingShown', false) as boolean) {
      return false
    }
    prefs.putSync('recentEditsOnboardingShown', true)
    prefs.flush()
    return true
  }

  cancel(): void {
    this.requestGeneration++
  }

  async load(append: boolean = false, pull: boolean = false): Promise<void> {
    if (append && (!this.hasMore || this.loading || this.appending)) {
      return
    }
    const generation = ++this.requestGeneration
    this.refreshing = pull
    this.loading = !append
    this.appending = append
    this.error = ''
    this.appendError = ''
    if (!append) {
      this.cache = []
      this.rows = []
      this.continueKey = ''
    }
    try {
      const params = new Map<string, string>([['action', 'query'], ['list', 'recentchanges'],
        ['rcprop', 'title|timestamp|ids|oresscores|sizes|tags|user|parsedcomment|comment|flags'],
        ['rcnamespace', '0'], ['rctype', 'edit|new'], ['rclimit', '50'], ['rcdir', 'older']])
      if (append && this.continueKey) params.set('rccontinue', this.continueKey)
      if (!this.codes.includes('latestRevision')) params.set('rctoponly', '1')
      const show: string[] = []
      if (!['allEditors', 'bot', 'human'].every((code: string) => this.codes.includes(code))) {
        if (this.codes.includes('bot')) show.push('bot')
        if (this.codes.includes('human')) show.push('!bot')
      }
      if (!['allEdits', 'minorEdits', 'nonMinorEdits'].every((code: string) => this.codes.includes(code))) {
        if (this.codes.includes('minorEdits')) show.push('minor')
        if (this.codes.includes('nonMinorEdits')) show.push('!minor')
      }
      if (this.codes.some((code: string) => code.startsWith('damaging') || code.startsWith('goodfaith'))) show.push('oresreview')
      if (show.length) params.set('rcshow', show.join('|'))
      const response = JSON.parse((await new MediaWikiService(new WikiSite(this.langCode))
        .query(params, new Map<string, string>([['Cache-Control', 'no-cache']]))).body) as ChangesEnvelope
      if (generation !== this.requestGeneration) return
      const changes = response.query?.recentchanges ?? []
      this.continueKey = response.continue?.rccontinue ?? ''
      this.hasMore = this.continueKey.length > 0
      const names = Array.from(new Set(changes.filter((item: ChangeRow) => !item.anon && item.user)
        .map((item: ChangeRow) => item.user ?? '')))
      let users: ChangeUser[] = []
      if (names.length) {
        const userResponse = JSON.parse((await new MediaWikiService(new WikiSite(this.langCode))
          .query(new Map<string, string>([['action', 'query'], ['list', 'users'],
            ['usprop', 'editcount|groups|registration|rights'], ['ususers', names.join('|')]]))).body) as ChangesEnvelope
        users = userResponse.query?.users ?? []
      }
      if (generation !== this.requestGeneration) return
      const filtered = changes.filter((item: ChangeRow) => this.includeScore(item) && this.includeEditor(item, users))
      const added = filtered.map((item: ChangeRow): RecentChange => {
        const stamp = new Date(item.timestamp ?? '')
        return { curRev: item.revid ?? 0, pageid: item.pageid ?? 0, title: item.title ?? '',
          user: item.user ?? '', anon: item.anon ?? false, date: stamp.toLocaleDateString(),
          time: stamp.toLocaleTimeString(), parsedComment: item.parsedcomment ?? item.comment ?? '',
          joinedTags: (item.tags ?? []).join(', '), diff: item.sizediff ?? 0 }
      })
      const known = new Set(this.cache.map((item: RecentChange) => item.curRev))
      this.cache = this.cache.concat(added.filter((item: RecentChange) => !known.has(item.curRev)))
    } catch (error) {
      if (generation !== this.requestGeneration) return
      if (append) this.appendError = `${error}`
      else this.error = `${error}`
    } finally {
      if (generation !== this.requestGeneration) return
      this.loading = false
      this.appending = false
      this.refreshing = false
      if (!this.error && !this.appendError) this.search(this.query)
    }
  }

  private includeEditor(item: ChangeRow, users: ChangeUser[]): boolean {
    const hasAnon = this.codes.includes('unregistered')
    const hasRegistered = this.codes.includes('registered')
    const experience = ['newcomers', 'learners', 'experiencedUsers']
      .filter((code: string) => this.codes.includes(code))
    if (item.anon) return hasAnon
    if (!hasRegistered && experience.length === 0) return false
    if (hasRegistered) return true
    const user = users.find((value: ChangeUser) => value.name === item.user)
    if (!user) return false
    if (experience.includes('learners')) return true
    const days = Math.trunc((Date.now() - Date.parse(user.registration ?? '')) / 86400000)
    if (experience.includes('newcomers') && (user.editcount ?? 0) <= 10 && days >= 0 && days <= 4) return true
    return experience.includes('experiencedUsers') && (user.editcount ?? 0) >= 500 && days >= 30
  }

  private includeScore(item: ChangeRow): boolean {
    const damaging = ['damagingGood', 'damagingMayProblems', 'damagingLikelyProblems', 'damagingBad']
    const goodfaith = ['goodfaithGood', 'goodfaithMayProblems', 'goodfaithLikelyProblems', 'goodfaithBad']
    const ranges: number[][] = [[0, 0.149], [0.149, 0.629], [0.629, 0.944], [0.944, 1],
      [0.75, 1], [0.647, 0.75], [0.25, 0.647], [0, 0.25]]
    const codes = damaging.concat(goodfaith)
    const selected = codes.filter((code: string) => this.codes.includes(code))
    if (!selected.length) return true
    if (!item.oresscores || Array.isArray(item.oresscores)) return false
    const scores = item.oresscores as ChangeScores
    const groups: string[][] = [damaging, goodfaith]
    return groups.every((group: string[]) => {
      const active = group.filter((code: string) => selected.includes(code))
      if (!active.length) return true
      const score = group === groups[0] ? scores.damaging?.true ?? 0 : scores.goodfaith?.true ?? 0
      return active.some((code: string) => {
        const range = ranges[codes.indexOf(code)]
        return score >= range[0] && score <= range[1]
      })
    })
  }

  applyFilter(context: common.UIAbilityContext, result?: PatrolFilterResult): void {
    this.context = context
    const prefs = preferences.getPreferencesSync(context, { name: `${context.applicationInfo.name}_preferences` })
    const raw = prefs.getSync('filterRecentEditsIncludedTypeCodes', '') as string
    let codes: string[] = ['allEdits', 'latestRevision', 'allEditors', 'unregistered', 'newcomers']
    if (raw) {
      try {
        const parsed = JSON.parse(raw) as string[]
        if (Array.isArray(parsed)) codes = parsed
      } catch {}
    }
    this.codes = codes
    const defaults = ['allEdits', 'latestRevision', 'allEditors', 'unregistered', 'newcomers']
    const userTypes = ['unregistered', 'registered', 'newcomers', 'learners', 'experiencedUsers']
    const changedUser = userTypes.filter((code: string) =>
      codes.includes(code) !== defaults.includes(code)).length
    this.filters = result?.count ?? changedUser + ['allEdits', 'latestRevision', 'allEditors']
      .filter((code: string) => !codes.includes(code)).length + codes
      .filter((code: string) => code.startsWith('damaging') || code.startsWith('goodfaith')).length
    const defaultCode = (prefs.getSync('languageApp', '') as string).split(',')[0] || this.langCode
    this.langCode = result?.langCode ?? (prefs.getSync('filterRecentEditsWikiCode', defaultCode) as string)
    this.continueKey = ''
    this.load()
  }

  closeSearch(): boolean {
    if (!this.searching) {
      return false
    }
    this.searching = false
    this.search('')
    return true
  }

  search(value: string): void {
    this.query = value
    const term = value.toLowerCase()
    this.rows = this.cache.filter((row: RecentChange) =>
      [row.title, row.user, row.joinedTags, row.parsedComment, row.date, row.time]
        .some((field: string) => field.toLowerCase().includes(term)))
    if (this.rows.length === 0 && this.hasMore && !this.appendError && !this.error) {
      this.load(true)
    }
  }

  parts(value: string): HighlightPart[] {
    const result: HighlightPart[] = []
    const term = this.query.toLowerCase()
    let start = 0
    while (term.length > 0) {
      const next = value.toLowerCase().indexOf(term, start)
      if (next < 0) {
        break
      }
      if (next > start) {
        result.push({ text: value.substring(start, next), matched: false })
      }
      start = next + term.length
      result.push({ text: value.substring(next, start), matched: true })
    }
    if (start < value.length) {
      result.push({ text: value.substring(start), matched: false })
    }
    return result
  }

  candidates(item: RecentChange): RecentChange[] {
    return this.cache.slice(0, this.cache.indexOf(item) + 1)
  }

  async thank(item: RecentChange): Promise<void> {
    const api = new MediaWikiService(new WikiSite(this.langCode))
    const response = JSON.parse((await api.query(new Map<string, string>([
      ['action', 'query'], ['meta', 'tokens'], ['type', 'csrf']
    ]), new Map<string, string>([['Cache-Control', 'no-cache']]))).body) as PatrolTokenEnvelope
    const token = response.query?.tokens?.csrftoken
    if (!token || token.endsWith('+\\')) throw new Error('No valid edit token')
    await api.postForm(new Map<string, string>([['action', 'thank']]),
      new Map<string, string>([['rev', `${item.curRev}`], ['token', token]]))
  }
}
