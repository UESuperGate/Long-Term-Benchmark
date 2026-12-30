import { AddPeopleUser, AddPeoplePageParams } from '../model/AddPeoplePage/InvitableUser'
import { InvitePeopleService, InviteCandidate } from './InvitePeopleService'

@ObservedV2
export class AddPeoplePageViewModel {
  service?: InvitePeopleService
  @Trace roomId: string = ''
  @Trace roomState: 'loading' | 'success' | 'failure' = 'loading'
  @Trace query: string = ''
  @Trace searchActive: boolean = false
  @Trace searchLoading: boolean = false
  @Trace suggestions: AddPeopleUser[] = []
  @Trace searchResults: AddPeopleUser[] = []
  @Trace selected: AddPeopleUser[] = []
  @Trace unknownIds: string[] = []
  @Trace showUnknownConfirm: boolean = false
  @Trace sending: boolean = false
  @Trace sendFinished: boolean = false
  @Trace sendError: string = ''
  private selfId: string = ''
  private searchVersion: number = 0
  private searchTimer: number = -1

  load(params?: AddPeoplePageParams): void {
    this.roomId = params?.roomId ?? ''
    this.roomState = params?.roomState ?? 'loading'
    this.suggestions = params?.suggestions ?? []
    this.searchResults = params?.searchResults ?? []
  }
  async refresh(): Promise<void> {
    if (!this.roomId || !this.service) { this.roomState = 'failure'; return }
    try {
      const room = await this.service.room(this.roomId)
      this.selfId = room.selfId
      const active = room.members.filter((user: InviteCandidate) => user.isAlreadyJoined || user.isAlreadyInvited)
        .map((user: InviteCandidate) => user.userId)
      this.suggestions = room.suggestions.filter((user: InviteCandidate) => user.userId !== room.selfId &&
        !active.includes(user.userId)).filter((user: InviteCandidate, index: number, all: InviteCandidate[]) =>
          all.findIndex((other: InviteCandidate) => other.userId === user.userId) === index).slice(0, 5)
      this.roomState = 'success'
    } catch (_) { this.roomState = 'failure'; this.suggestions = [] }
  }
  setQuery(value: string): void {
    this.query = value
    this.searchActive = true
    this.searchVersion++
    clearTimeout(this.searchTimer)
    this.searchLoading = false
    const version = this.searchVersion
    const complete = value.length <= 255 && /^@\S*?:[A-Za-z0-9.-]+(:[0-9]{2,5})?$/.test(value) && value !== this.selfId
    this.searchResults = complete ? [{ userId: value }] : []
    if (value.length < 3 || !this.service) return
    this.searchTimer = setTimeout(() => this.search(value, complete, version), 250)
  }
  private async search(value: string, complete: boolean, version: number): Promise<void> {
    if (!this.service || version !== this.searchVersion) return
    this.searchLoading = true
    let results: InviteCandidate[] = []
    try { results = (await this.service.searchUsers(value, 10)).filter((user: InviteCandidate) => user.userId !== this.selfId).slice(0, 10) }
    catch (_) { results = [] }
    if (complete && !results.some((user: InviteCandidate) => user.userId === value)) {
      let profile: InviteCandidate | undefined
      try { profile = await this.service.profile(value) } catch (_) {}
      results = [profile ?? { userId: value, isUnresolved: true }, ...results]
    }
    if (version === this.searchVersion) { this.searchResults = results; this.searchLoading = false }
  }
  closeSearch(): void { this.searchActive = false; this.setQuery(''); this.searchActive = false }
  has(userId: string): boolean { return this.selected.some((user: AddPeopleUser) => user.userId === userId) }
  toggle(user: AddPeopleUser): void {
    if (user.isAlreadyInvited || user.isAlreadyJoined) return
    if (this.has(user.userId)) {
      this.selected = this.selected.filter((item: AddPeopleUser) => item.userId !== user.userId)
      this.unknownIds = this.unknownIds.filter((id: string) => id !== user.userId)
    } else {
      this.selected = [...this.selected, user]
      this.unknownIds = [...this.unknownIds, user.userId]
      this.checkIdentity(user.userId)
    }
  }
  private async checkIdentity(userId: string): Promise<void> {
    try {
      if (this.service && await this.service.hasLocalIdentity(userId))
        this.unknownIds = this.unknownIds.filter((id: string) => id !== userId)
    } catch (_) {}
  }
  unknownUsers(): AddPeopleUser[] { return this.selected.filter((user: AddPeopleUser) => this.unknownIds.includes(user.userId)) }
  removeUnknown(): void {
    const unknown = this.unknownIds
    this.selected = this.selected.filter((user: AddPeopleUser) => !unknown.includes(user.userId))
    this.unknownIds = []
    this.showUnknownConfirm = false
  }
  canInvite(): boolean { return this.selected.length > 0 && !this.sending && this.roomState === 'success' }
  async finish(confirmed: boolean = false): Promise<void> {
    if (!this.canInvite()) return
    if (!confirmed && this.unknownUsers().length) { this.showUnknownConfirm = true; return }
    this.showUnknownConfirm = false
    this.sending = true
    let failed = false
    if (!this.service) { this.sendError = 'Invitation service unavailable'; this.sending = false; return }
    for (const user of this.selected) {
      try { await this.service.invite(this.roomId, user.userId) }
      catch (_) { failed = true }
    }
    this.sending = false
    if (failed) this.sendError = 'Unable to invite some users'
    this.sendFinished = true
  }
  stop(): void { clearTimeout(this.searchTimer); this.searchVersion++ }
}
