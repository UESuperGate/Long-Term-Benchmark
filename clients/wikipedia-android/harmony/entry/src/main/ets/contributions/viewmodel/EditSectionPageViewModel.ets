import { EditArgs, EditPreferences, EditResult, EditSummary, MediaResult } from '../model/EditSectionPage/Section'
import { mainShell } from '../../launch/MainShell'
import { MediaWikiService } from '../../shared/MediaWikiService'
import { WikiSite } from '../../shared/WikiSite'
import { EditSectionService } from './EditSectionService'

interface SlotsFields { main?: SectionSlot }
interface TokensFields { csrftoken?: string }
interface EditFields { newrevid?: number }


interface SectionSlot { content?: string }
interface SectionRevision { revid?: number; slots?: SlotsFields }
interface SectionPage { revisions?: SectionRevision[] }
interface SectionQuery { pages?: SectionPage[]; tokens?: TokensFields }
interface SectionResponse { query?: SectionQuery; edit?: EditFields }

// TODO(data-layer) Replace process-local preferences and summary history.
const preferences: EditPreferences = new EditPreferences()
let history: EditSummary[] = []

@ObservedV2
export class EditSectionPageViewModel {
  @Trace args: EditArgs = {}
  @Trace stage: number = 0
  @Trace text: string = ''
  @Trace summary: string = ''
  @Trace modified: boolean = false
  @Trace busy: boolean = false
  @Trace allowed: boolean = false
  @Trace error: string = ''
  @Trace dialog: string = ''
  @Trace minor: boolean = false
  @Trace watch: boolean = false
  @Trace captcha: boolean = false
  @Trace token: string = ''
  @Trace challenge: string = ''
  @Trace query: string = ''
  @Trace matches: number[] = []
  @Trace index: number = 0
  @Trace tooltip: boolean = false
  @Trace autoNotices: boolean = preferences.autoNotices
  @Trace skipTalk: boolean = false
  @Trace signedIn: boolean = false
  @Trace preview: string = ''
  @Trace suggestions: EditSummary[] = []
  @Trace prefs: EditPreferences = preferences
  original: string = ''
  media: MediaResult = {}
  start: number = 0
  end: number = 0
  target: string = ''
  private prompts: string[] = []
  private undo: string[] = []
  private redo: string[] = []
  private captchaId: string = ''
  private revision: number = 0

  async initialize(args: EditArgs): Promise<void> {
    this.args = args
    this.media = args
    this.watch = args.watched ?? false
    this.signedIn = mainShell.accountName.length > 0
    this.busy = true
    await this.loadOriginalSection()
  }

  private async loadOriginalSection(): Promise<void> {
    try {
      const result = await new EditSectionService(this.args.wikiSite ?? 'en')
        .load(this.args.title ?? '', this.args.sectionId ?? -1)
      this.args.title = result.title
      this.original = result.text
      this.text = result.text
      this.revision = result.revision
      this.args.editingAllowed = result.allowed
      this.error = result.error
      if (!this.error) this.loaded()
    } catch (failure) {
      this.error = `${failure}`
      this.allowed = false
    } finally { this.busy = false }
  }

  async loadSection(): Promise<void> {
    if (!this.addImage() || !this.args.title || this.args.sectionWikitext !== undefined) return
    const site = new WikiSite(this.args.wikiSite ?? 'en')
    const api = new MediaWikiService(site)
    try {
      const response = JSON.parse((await api.query(new Map<string, string>([
        ['action', 'query'], ['prop', 'revisions'], ['rvprop', 'content|ids'], ['rvslots', 'main'],
        ['rvsection', '0'], ['titles', this.args.title]
      ]))).body) as SectionResponse
      const revision = response.query?.pages?.[0]?.revisions?.[0]
      const content = revision?.slots?.main?.content
      if (content === undefined) throw new Error('No section content')
      this.args.revId = revision?.revid ?? 0
      this.original = content
      this.text = this.original
      this.error = ''
    } catch (error) {
      this.allowed = false
      this.error = `${error}`
      throw error instanceof Error ? error : new Error(String(error))
    }
  }

  loaded(): void {
    this.error = ''
    this.allowed = this.args.editingAllowed ?? true
    if ((!this.signedIn || mainShell.temporary) && !preferences.accountSeen) {
      this.prompts.push('account')
      preferences.accountSeen = true
    } else if (this.args.editNotices?.length) {
      if (this.autoNotices) {
        this.prompts.push('notices')
      } else if (!preferences.tooltipSeen) {
        preferences.tooltipSeen = true
        this.tooltip = true
      }
    }
    if (preferences.talkPrompt && (/^(User talk|Talk|讨论|用户讨论):/i.test(this.args.title ?? '') ||
      this.args.invokeSource?.startsWith('TALK_TOPIC'))) {
      this.prompts.push('talk')
    }
    this.dismiss()
    const words = this.args.sectionHighlightText?.trim().split(/\s+/)
    if (words && words[0]) {
      let first = -1
      let pos = 0
      for (let word of words) {
        pos = this.text.indexOf(word, pos)
        if (pos < 0) {
          first = this.text.indexOf(words[words.length - 1])
          pos = first
          break
        }
        if (first < 0) {
          first = pos
        }
      }
      if (first >= 0) {
        this.start = first
        this.end = pos + words[words.length - 1].length
      }
    }
  }

  dismiss(): void {
    if (this.dialog === 'talk') {
      preferences.talkPrompt = !this.skipTalk
    }
    this.dialog = this.prompts.shift() ?? ''
  }

  changeNotices(value: boolean): void {
    this.autoNotices = value
    preferences.autoNotices = value
  }

  addImage(): boolean {
    return this.args.invokeSource === 'EDIT_ADD_IMAGE'
  }

  enabled(): boolean {
    return this.allowed && this.modified && !this.busy
  }

  update(value: string): void {
    if (this.text === value) {
      return
    }
    this.undo.push(this.text)
    this.redo = []
    this.text = value
    this.modified = true
  }

  reverse(forward: boolean): void {
    const old = (forward ? this.redo : this.undo).pop()
    if (old !== undefined) {
      const next = forward ? this.undo : this.redo
      next.push(this.text)
      this.text = old
      this.end = this.start = Math.min(old.length, this.start)
    }
  }

  insert(value: string): void {
    this.update(this.text.slice(0, this.start) + value + this.text.slice(this.end))
    this.start += value.length
    this.end = this.start
  }

  wrap(left: string, right: string): void {
    const selected = this.text.slice(this.start, this.end)
    if (!selected && this.text.slice(0, this.start).endsWith(left) && this.text.slice(this.end).startsWith(right)) {
      this.start -= left.length
      this.end += right.length
      this.insert('')
      return
    }
    const start = this.start
    this.insert(selected.startsWith(left) && selected.endsWith(right) ?
      selected.slice(left.length, -right.length) : left + selected + right)
    this.start = selected ? start : start + left.length
    if (!selected) {
      this.end = this.start
    }
  }

  insertMedia(result: MediaResult): void {
    this.media = result
    const fields = ['File:' + (result.extraImageTitle ?? '').replace(/^File:/i, ''), result.resultImageType,
      result.resultImagePos, result.resultImageSize, result.resultImageAlt ? 'alt=' + result.resultImageAlt : '',
      result.resultImageCaption]
    const tag = '[[' + fields.filter((item: string | undefined) => !!item).join('|') + ']]'
    const pos = this.addImage() ? 0 : this.start
    this.start = this.end = pos
    this.insert(tag + (this.addImage() ? '\n' : ''))
    this.start = pos
    this.end = pos + tag.length
    if (this.addImage()) {
      void this.showPreview()
    }
  }

  link(): string {
    const selection = this.text.slice(this.start, this.end)
    if (selection && !selection.includes('[[')) {
      return selection.replace(/^[.,;?!]+|[.,;?!]+$/g, '')
    }
    const pos = this.text.lastIndexOf('[[', this.start)
    return pos < 0 || this.text.slice(pos, this.start).includes(']]') ? '' :
      this.text.slice(pos + 2).split(']]')[0].split('|')[0].trim()
  }

  search(value: string): void {
    this.query = value
    this.index = 0
    const offsets: number[] = []
    if (value.length) {
      const body = this.text.toLowerCase()
      const pattern = value.toLowerCase()
      for (let i = body.indexOf(pattern); i >= 0; i = body.indexOf(pattern, i + value.length)) {
        offsets.push(i)
      }
    }
    this.matches = offsets
  }

  move(by: number, jump: boolean): void {
    const count = this.matches.length
    if (count) {
      this.index = jump ? (by > 0 ? count - 1 : 0) : (this.index + count + by) % count
    }
  }

  setSummary(value: string, suggest: boolean = false): void {
    this.summary = value.slice(0, 255)
    this.suggestions = suggest && value.length >= 2 ? (this.args.summaries ?? history).filter((item: EditSummary) =>
      item.summary !== value && item.summary.toLowerCase().startsWith(value.toLowerCase())) : []
  }

  async showPreview(): Promise<void> {
    this.stage = 1
    this.busy = true
    try {
      this.preview = await new EditSectionService(this.args.wikiSite ?? 'en').preview(this.text)
    } catch (failure) {
      this.error = `${failure}`
      this.stage = 0
    } finally { this.busy = false }
  }

  async save(done: (result: EditResult) => void): Promise<void> {
    if (this.busy) {
      return
    }
    this.busy = true
    this.captcha = false
    if (this.summary) {
      history = history.filter((entry: EditSummary) => entry.summary !== this.summary)
      history.unshift({ summary: this.summary, lastUsed: Date.now() })
    }
    if (this.addImage()) {
      this.saveImageEdit(done).catch((error: Error) => {
        this.busy = false
        this.error = `${error}`
      })
      return
    }
    try {
      const posted = await new EditSectionService(this.args.wikiSite ?? 'en').save(this.args.title ?? '',
        this.args.sectionId ?? -1, this.revision, this.text, this.summary, this.minor, this.watch,
        this.captchaId, this.token)
      if (posted.captchaId) {
        this.captcha = true
        this.captchaId = posted.captchaId
        this.token = ''
        return
      }
      done({ extraSectionId: this.args.sectionId ?? -1, extraRevId: posted.revision })
    } catch (failure) {
      const message = `${failure}`
      if (message.includes('editconflict')) { this.stage = 0; this.dialog = 'conflict' }
      else { this.error = message; this.dialog = 'retry' }
    } finally { this.busy = false }
  }

  private async saveImageEdit(done: (result: EditResult) => void): Promise<void> {
    if (!this.args.title) throw new Error('Missing article title')
    const api = new MediaWikiService(new WikiSite(this.args.wikiSite ?? 'en'))
    const tokenResponse = JSON.parse((await api.query(new Map<string, string>([
      ['action', 'query'], ['meta', 'tokens'], ['type', 'csrf']
    ]), new Map<string, string>([['Cache-Control', 'no-cache']]))).body) as SectionResponse
    const token = tokenResponse.query?.tokens?.csrftoken
    if (!token || token.endsWith('+\\')) throw new Error('No edit token')
    const fields = new Map<string, string>([['title', this.args.title], ['section', '0'],
      ['text', this.text], ['summary', this.summary], ['token', token], ['matags', 'app-suggestededit']])
    if (this.args.revId) fields.set('baserevid', `${this.args.revId}`)
    const response = JSON.parse((await api.postForm(new Map<string, string>([['action', 'edit']]), fields)).body) as SectionResponse
    const revision = response.edit?.newrevid
    if (!revision) throw new Error('Edit response has no revision id')
    this.busy = false
    done({ extraSectionId: 0, extraRevId: revision })
  }

  dispose(): void {
  }
}
