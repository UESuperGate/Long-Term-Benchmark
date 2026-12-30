import { RevisionDiffLine } from '../model/ArticleEditDetailsPage/RevisionDiffLine'
import { EditDetailsRepository } from '../model/ArticleEditDetailsPage/EditDetailsRepository'
import { common } from '@kit.AbilityKit'

interface DataFieldsEditFields { newrevid?: number }
interface DataFields { edit?: DataFieldsEditFields }
interface DataFields2RollbackFields { revid?: number }
interface DataFields2 { rollback?: DataFields2RollbackFields }


@ObservedV2
export class ArticleEditDetailsPageViewModel {
  @Trace pageTitle: string = ''
  @Trace pageId: number = -1
  @Trace revisionFromId: number = -1
  @Trace revisionToId: number = -1
  @Trace revisionFromUser: string = ''
  @Trace revisionToUser: string = ''
  @Trace revisionFromTime: string = ''
  @Trace revisionToTime: string = ''
  @Trace revisionFromComment: string = ''
  @Trace revisionToComment: string = ''
  @Trace diffSize: number = 0
  @Trace damagingProbability: number = -1
  @Trace goodFaithProbability: number = -1
  @Trace canGoForward: boolean = false
  @Trace hasRollbackRights: boolean = false
  @Trace isWatched: boolean = false
  @Trace hasWatchlistExpiry: boolean = false
  @Trace loggedIn: boolean = false
  @Trace currentUser: string = ''
  @Trace fromRecentEdits: boolean = false
  @Trace state: string = 'loading'
  @Trace lines: RevisionDiffLine[] = []
  @Trace thanked: boolean = false
  @Trace message: string = ''
  siteCode: string = 'en'
  private context?: common.Context

  configure(pageTitle: string, pageId: number, revisionFromId: number, revisionToId: number,
    invokeSource: string, loggedIn: boolean, currentUser: string, siteCode: string = 'en',
    context?: common.Context): Promise<void> {
    this.pageTitle = pageTitle
    this.pageId = pageId
    this.revisionFromId = revisionFromId
    this.revisionToId = revisionToId
    this.fromRecentEdits = invokeSource === 'SUGGESTED_EDITS_RECENT_EDITS'
    this.loggedIn = loggedIn
    this.currentUser = currentUser
    this.siteCode = siteCode
    this.context = context
    return this.load()
  }

  async load(): Promise<void> {
    this.state = 'loading'
    this.message = ''
    try {
      const result = await EditDetailsRepository.load(this.siteCode, this.pageTitle, this.pageId,
        this.revisionFromId, this.revisionToId)
      this.pageId = result.pageId
      this.revisionFromId = result.fromId
      this.revisionToId = result.toId
      this.isWatched = result.watched
      this.hasWatchlistExpiry = result.expiry
      this.hasRollbackRights = result.rollback
      this.setRevisions(result.from.user ?? '', result.to.user ?? '', result.from.timestamp ?? '',
        result.to.timestamp ?? '', result.from.parsedcomment ?? '', result.to.parsedcomment ?? '',
        (result.to.size ?? 0) - (result.from.size ?? 0), result.lines, result.canGoForward)
    } catch (error) {
      this.message = String(error)
      if (this.message.includes('403')) this.showProtected()
      else this.showError()
    }
  }

  setRevisions(fromUser: string, toUser: string, fromTime: string, toTime: string,
    fromComment: string, toComment: string, diffSize: number, lines: RevisionDiffLine[],
    canGoForward: boolean): void {
    this.revisionFromUser = fromUser
    this.revisionToUser = toUser
    this.revisionFromTime = fromTime
    this.revisionToTime = toTime
    this.revisionFromComment = fromComment
    this.revisionToComment = toComment
    this.diffSize = diffSize
    this.lines = lines
    this.canGoForward = canGoForward
    this.state = 'ready'
  }

  showProtected(): void { this.state = 'protected' }
  showError(): void { this.state = 'error' }

  async goBackward(): Promise<void> {
    if (this.revisionFromId <= 0) return
    this.revisionToId = this.revisionFromId
    await this.load()
  }

  async goForward(): Promise<void> {
    if (!this.canGoForward) return
    try {
      const next = await EditDetailsRepository.nextRevision(this.siteCode, this.pageId, this.revisionToId)
      if (next > 0) {
        this.revisionToId = next
        this.revisionFromId = -1
        await this.load()
      }
    } catch (error) { this.message = String(error) }
  }

  toggleLine(id: number): void {
    this.lines = this.lines.map((line: RevisionDiffLine) => {
      if (line.id === id && line.type === 'same') line.expanded = !line.expanded
      return line
    })
  }

  async toggleWatch(): Promise<void> {
    if (!this.context || !this.loggedIn) return
    const fields = new Map<string, string>([['titles', this.pageTitle], ['expiry', 'never']])
    if (this.isWatched) fields.set('unwatch', '1')
    try {
      await EditDetailsRepository.write(this.context, this.siteCode, 'watch', 'watch', fields)
      this.isWatched = !this.isWatched
    } catch (error) { this.message = String(error) }
  }

  async thank(): Promise<void> {
    if (!this.context || !this.loggedIn) return
    try {
      await EditDetailsRepository.write(this.context, this.siteCode, 'thank', 'csrf',
        new Map<string, string>([['rev', String(this.revisionToId)]]))
      this.thanked = true
    } catch (error) { this.message = String(error) }
  }

  async undo(comment: string): Promise<void> {
    if (!this.context || !this.loggedIn || this.revisionFromId <= 0) return
    try {
      const body = await EditDetailsRepository.write(this.context, this.siteCode, 'edit', 'csrf',
        new Map<string, string>([['title', this.pageTitle], ['summary', comment],
          ['undo', String(this.revisionToId)], ['matags', 'app-undo']]))
      const result = JSON.parse(body) as DataFields
      if (!result.edit) throw new Error('Undo response missing edit')
      this.revisionToId = result.edit.newrevid ?? 0
      await this.load()
    } catch (error) { this.message = String(error) }
  }

  async rollback(): Promise<void> {
    if (!this.context || !this.loggedIn || !this.hasRollbackRights) return
    try {
      const body = await EditDetailsRepository.write(this.context, this.siteCode, 'rollback', 'rollback',
        new Map<string, string>([['title', this.pageTitle], ['user', this.revisionToUser],
          ['matags', 'app-rollback']]))
      const result = JSON.parse(body) as DataFields2
      this.revisionToId = result.rollback?.revid ?? 0
      await this.load()
    } catch (error) { this.message = String(error) }
  }
}
