import { InvitableUser, InvitePeoplePageParams } from '../model/InvitePeoplePage/InvitableUser'
import { InvitePeopleService, InviteCandidate } from './InvitePeopleService'

@ObservedV2
export class InvitePeoplePageViewModel {
  service?: InvitePeopleService
  @Trace roomId: string = ''
  @Trace roomState: 'loading' | 'success' | 'failure' = 'loading'
  @Trace query: string = ''
  @Trace isSearchActive: boolean = false
  @Trace showSearchLoader: boolean = false
  @Trace suggestions: InvitableUser[] = []
  @Trace searchResults: InvitableUser[] = []
  @Trace selectedUsers: InvitableUser[] = []
  @Trace unknownIds: string[] = []
  @Trace showUnknownConfirm: boolean = false
  @Trace sending: boolean = false
  @Trace sendFinished: boolean = false
  @Trace sendError: string = ''
  @Trace createdRoomId: string = ''
  @Trace isDirect: boolean = false
  private selfId: string = ''
  private members: InviteCandidate[] = []
  private searchVersion: number = 0
  private searchTimer: number = -1

  load(params?: InvitePeoplePageParams): void {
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
      this.isDirect = room.isDirect
      this.members = room.members
      const active = room.members.filter((user: InviteCandidate) => user.isAlreadyJoined || user.isAlreadyInvited)
        .map((user: InviteCandidate) => user.userId)
      this.suggestions = room.suggestions.filter((user: InviteCandidate) => user.userId !== this.selfId &&
        !active.includes(user.userId)).filter((user: InviteCandidate, index: number, all: InviteCandidate[]) =>
          all.findIndex((other: InviteCandidate) => other.userId === user.userId) === index).slice(0, 5)
      this.roomState = 'success'
    } catch (_) { this.roomState = 'failure'; this.suggestions = [] }
  }
  setQuery(value: string): void {
    this.query = value
    this.isSearchActive = true
    this.searchVersion++
    clearTimeout(this.searchTimer)
    this.showSearchLoader = false
    const version = this.searchVersion
    const complete = value.length <= 255 && /^@\S*?:[A-Za-z0-9.-]+(:[0-9]{2,5})?$/.test(value) && value !== this.selfId
    this.searchResults = complete ? [{ userId: value }] : []
    if (value.length < 3 || !this.service) return
    this.searchTimer = setTimeout(() => this.search(value, complete, version), 250)
  }
  private async search(value: string, complete: boolean, version: number): Promise<void> {
    if (!this.service || version !== this.searchVersion) return
    this.showSearchLoader = true
    let results: InviteCandidate[] = []
    try { results = (await this.service.searchUsers(value, 10)).filter((user: InviteCandidate) => user.userId !== this.selfId).slice(0, 10) }
    catch (_) { results = [] }
    if (complete && !results.some((user: InviteCandidate) => user.userId === value)) {
      let profile: InviteCandidate | undefined
      try { profile = await this.service.profile(value) } catch (_) {}
      results = [profile ?? { userId: value, isUnresolved: true }, ...results]
    }
    if (version === this.searchVersion) { this.searchResults = results; this.showSearchLoader = false }
  }
  closeSearch(): void { this.isSearchActive = false; this.setQuery(''); this.isSearchActive = false }
  toggleUser(user: InvitableUser): void {
    if (user.isAlreadyJoined || user.isAlreadyInvited) return
    if (this.selected(user)) {
      this.selectedUsers = this.selectedUsers.filter((item: InvitableUser) => item.userId !== user.userId)
      this.unknownIds = this.unknownIds.filter((id: string) => id !== user.userId)
    } else {
      this.selectedUsers = [...this.selectedUsers, user]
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
  selected(user: InvitableUser): boolean {
    return this.selectedUsers.some((item: InvitableUser) => item.userId === user.userId)
  }
  unknownUsers(): InvitableUser[] { return this.selectedUsers.filter((user: InvitableUser) => this.unknownIds.includes(user.userId)) }
  removeUnknown(): void {
    const unknown = this.unknownIds
    this.selectedUsers = this.selectedUsers.filter((user: InvitableUser) => !unknown.includes(user.userId))
    this.unknownIds = []
    this.showUnknownConfirm = false
  }
  canInvite(): boolean { return this.selectedUsers.length > 0 && !this.sending && this.roomState === 'success' }
  async submit(confirmed: boolean = false): Promise<void> {
    if (!this.canInvite()) return
    if (!confirmed && this.unknownUsers().length) { this.showUnknownConfirm = true; return }
    this.showUnknownConfirm = false
    this.sending = true
    this.sendError = ''
    if (!this.service) { this.sendError = 'Invitation service unavailable'; this.sending = false; return }
    if (this.isDirect) {
      try {
        const original = this.members.slice(0, 100).filter((user: InviteCandidate) => user.isAlreadyJoined || user.isAlreadyInvited)
          .map((user: InviteCandidate) => user.userId)
        const ids = [...original, ...this.selectedUsers.map((user: InvitableUser) => user.userId)]
          .filter((id: string, index: number, all: string[]) => id !== this.selfId && all.indexOf(id) === index)
        this.createdRoomId = await this.service.createGroupFromDirect(this.roomId, ids)
        this.sendFinished = true
      } catch (e) { this.sendError = String(e) }
    } else {
      let failed = false
      for (const user of this.selectedUsers) {
        try { await this.service.invite(this.roomId, user.userId) } catch (_) { failed = true }
      }
      this.sendFinished = true
      if (failed) this.sendError = 'Unable to invite some users'
    }
    this.sending = false
  }
  stop(): void { clearTimeout(this.searchTimer); this.searchVersion++ }
}
