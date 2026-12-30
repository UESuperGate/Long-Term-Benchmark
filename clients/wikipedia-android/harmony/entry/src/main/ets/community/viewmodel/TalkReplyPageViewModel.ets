import { TalkReplyArgs, TalkReplyResult } from '../model/TalkReplyPage/TalkReplyModels'
import { TalkApi } from '../model/TalkApi'
import { TalkLocalStore } from '../model/TalkLocalStore'
import { TalkTemplateRecord } from '../model/TalkTemplatesPage/TalkTemplateRecord'

@ObservedV2
export class TalkReplyPageViewModel {
  @Trace pageTitle: string = ''
  @Trace parentSubject: string = ''
  @Trace topicId: string = ''
  @Trace topicAuthor: string = ''
  @Trace topicBody: string = ''
  @Trace subject: string = ''
  @Trace body: string = ''
  @Trace fromDiff: boolean = false
  @Trace templateManagement: boolean = false
  @Trace exampleTemplate: boolean = false
  @Trace selectedTemplateSubject: string = ''
  @Trace selectedTemplateBody: string = ''
  @Trace modified: boolean = false
  @Trace preview: boolean = false
  @Trace loading: boolean = false
  @Trace subjectError: boolean = false
  @Trace bodyError: boolean = false
  @Trace duplicateSubject: boolean = false
  @Trace loggedIn: boolean = false
  @Trace temporaryAccount: boolean = false
  @Trace tempAccountsEnabled: boolean = true
  @Trace showTempAccountInfo: boolean = false
  @Trace templateSaved: boolean = false
  @Trace mentionSuggestions: string[] = []
  @Trace selectedFormat: string = ''
  @Trace errorMessage: string = ''
  @Trace previewHtml: string = ''
  @Trace pageExists: boolean = false
  @Trace templates: TalkTemplateRecord[] = []
  private api: TalkApi = new TalkApi()
  private localStore?: TalkLocalStore
  private mentionGeneration: number = 0
  private static drafts: Map<string, string> = new Map<string, string>()

  setStore(store: TalkLocalStore): void { this.localStore = store }

  configure(args: TalkReplyArgs): void {
    this.pageTitle = args.pageTitle || ''
    this.parentSubject = args.parentSubject || ''
    this.topicId = args.item?.id || args.topicId || ''
    this.topicAuthor = args.item?.author || args.topicAuthor || ''
    this.topicBody = args.item?.html || args.topicHtml || args.topicBody || ''
    this.subject = args.undoSubject || args.subject || args.selectedTemplateSubject || ''
    this.body = args.undoBody || TalkReplyPageViewModel.drafts.get(this.topicId) || args.body || args.selectedTemplateBody || ''
    this.fromDiff = args.fromDiff === true
    this.templateManagement = args.templateManagement === true
    this.exampleTemplate = args.exampleTemplate === true
    this.selectedTemplateSubject = args.selectedTemplateSubject || ''
    this.selectedTemplateBody = args.selectedTemplateBody || ''
    this.modified = false
    this.preview = false
    this.api = new TalkApi(args.languageCode || 'en')
    this.showTempAccountInfo = false
    this.initialize().catch((error: Error) => { this.errorMessage = error.message })
  }

  private async initialize(): Promise<void> {
    if (this.fromDiff && this.localStore) {
      try { this.templates = await this.localStore.templates() } catch (_) { this.templates = [] }
    }
    if (!this.pageTitle) return
    try {
      const response = await this.api.pageInfo(this.pageTitle)
      this.pageExists = !!response.query?.pages?.[0]?.pageid
      const user = response.query?.userinfo
      this.loggedIn = !!user?.name && !user.anon
      this.temporaryAccount = !!user?.name && user.name.startsWith('~')
      this.tempAccountsEnabled = response.query?.autocreatetempuser?.enabled === true
      this.showTempAccountInfo = !this.loggedIn || this.temporaryAccount
    } catch (error) { this.errorMessage = (error as Error).message }
  }

  isNewTopic(): boolean { return this.topicId.length === 0 && !this.fromDiff }
  showSubject(): boolean { return this.isNewTopic() || this.fromDiff }
  canContinue(): boolean { return this.body.trim().length > 0 && !this.duplicateSubject && !this.loading }

  updateSubject(value: string): void {
    this.subject = value
    this.modified = true
    this.subjectError = false
    this.bodyError = false
    this.duplicateSubject = !this.selectedTemplateSubject && this.templates.some((item: TalkTemplateRecord) => item.subject === value)
  }

  updateBody(value: string): void {
    this.body = value
    this.modified = true
    this.bodyError = false
    this.subjectError = false
    this.duplicateSubject = !this.selectedTemplateSubject && this.templates.some((item: TalkTemplateRecord) => item.subject === value)
    const mention = value.match(/(?:^|[ \n])@([^ \n]*)$/)
    this.mentionGeneration++
    const generation = this.mentionGeneration
    this.mentionSuggestions = []
    if (!mention) return
    const prefix = mention[1]
    if (!prefix) {
      this.mentionSuggestions = this.topicAuthor ? [this.topicAuthor] : []
      return
    }
    setTimeout(() => {
      if (generation !== this.mentionGeneration) return
      this.api.users(prefix).then((users: string[]) => {
        if (generation !== this.mentionGeneration) return
        const author = this.topicAuthor.toLowerCase().startsWith(prefix.toLowerCase()) ? [this.topicAuthor] : []
        this.mentionSuggestions = author.concat(users.filter((user: string) => !author.includes(user)))
      }).catch(() => { if (generation === this.mentionGeneration) this.mentionSuggestions = [] })
    }, 200)
  }

  addMention(name: string): void {
    this.body = this.body.replace(/@[^ \n]*$/, '@[[User:' + name + '|' + name + ']]')
    this.mentionSuggestions = []
  }

  validate(): boolean {
    this.subjectError = this.isNewTopic() && this.subject.trim().length === 0
    this.bodyError = this.body.trim().length === 0
    return !this.subjectError && !this.bodyError && !this.duplicateSubject
  }

  previewWikitext(): string {
    const subject = this.subject.trim()
    return subject ? '==' + subject + '==\n' + this.body.trim() : this.body.trim()
  }

  async preparePreview(): Promise<void> {
    this.preview = true
    this.loading = true
    const title = this.pageExists ? this.pageTitle : 'Main Page'
    try { this.previewHtml = await this.api.preview(title, this.previewWikitext()) }
    catch (error) { this.previewHtml = (error as Error).message }
    finally { this.loading = false }
  }

  async publish(): Promise<number> {
    this.loading = true
    try {
      const revision = await this.api.publish(this.pageTitle, this.topicId, this.subject.trim(), this.body.trim())
      TalkReplyPageViewModel.drafts.delete(this.topicId)
      if (!this.loggedIn && this.localStore) await this.localStore.setNumber('lastAnonEditTime', Date.now())
      return revision
    } finally { this.loading = false }
  }

  retainDraft(): void {
    if (this.topicId && this.body.trim()) {
      TalkReplyPageViewModel.drafts.delete(this.topicId)
      TalkReplyPageViewModel.drafts.set(this.topicId, this.body)
      if (TalkReplyPageViewModel.drafts.size > 10) {
        const oldest = Array.from(TalkReplyPageViewModel.drafts.keys())[0]
        if (oldest) TalkReplyPageViewModel.drafts.delete(oldest)
      }
    }
  }

  async saveTemplate(subject: string, selectedId: number = 0): Promise<void> {
    if (!this.localStore) throw new Error('Local store is unavailable')
    await this.localStore.saveTemplate(subject, this.body.trim(), selectedId)
    this.templateSaved = true
  }

  result(revisionId: number, code?: 'ok' | 'backFromTopic' | 'editSuccess' | 'saveTemplate'): TalkReplyResult {
    const resultCode = code ?? (this.fromDiff ? (this.templateSaved ? 'saveTemplate' : 'editSuccess') : 'ok')
    return { resultCode: resultCode, newRevisionId: revisionId, subject: this.subject, body: this.body,
      topicId: this.topicId || undefined, templateSaved: this.templateSaved }
  }
}
