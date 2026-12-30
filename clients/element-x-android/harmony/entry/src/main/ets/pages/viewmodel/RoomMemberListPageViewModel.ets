import { Member, MemberListInput } from '../model/RoomMemberListPage/Member'

@ObservedV2
export class RoomMemberListPageViewModel {
  @Trace query: string = ''
  @Trace banned: boolean = false
  @Trace members: Member[] = []
  @Trace loading: boolean = true
  @Trace failure: string = ''
  @Trace selected: Member | undefined = undefined
  @Trace sheet: boolean = false
  @Trace action: string = ''
  @Trace progress: string = ''
  @Trace input: MemberListInput = {}
  load(input?: MemberListInput): void {
    this.input = input ?? {}
    this.failure = this.input.failure ?? ''
    this.members = this.input.members ?? []
    this.loading = !this.input.failure && this.input.members === undefined
  }

  showSections(): boolean {
    return !!this.input.canBan && this.members.some((m: Member) => m.section === 'banned')
  }

  filter(section: string): Member[] {
    const query = this.query.trim().toLowerCase()
    return this.members.filter((m: Member) => m.section === section &&
      (m.userId.toLowerCase().includes(query) || (m.displayName ?? '').toLowerCase().includes(query)))
  }

  empty(): boolean {
    return this.banned ? this.filter('banned').length === 0 :
      this.filter('joined').length + this.filter('invited').length === 0
  }

  select(member: Member): void {
    if (this.progress !== '') { return }
    this.selected = member
    this.sheet = true
  }

  canModerate(): boolean {
    return (this.input.power ?? 0) > (this.selected?.power ?? 0)
  }

  confirm(action: string): void {
    this.sheet = false
    this.action = action
  }

  submit(reason: string): void {
    const member = this.selected
    if (!member || !this.canModerate()) { return }
    if (!this.input.performModeration) { this.progress = 'failure'; return }
    this.progress = this.action
    const action = this.action
    this.action = ''
    this.input.performModeration(action, member.userId, reason).then(() => {
      this.members = this.members.filter((m: Member) => m.userId !== member.userId)
      if (action === 'ban') {
        const bannedMember: Member = {
          userId: member.userId, displayName: member.displayName, avatarUrl: member.avatarUrl,
          displayedStatus: member.displayedStatus, rawStatus: member.rawStatus,
          section: 'banned', power: member.power, role: member.role, identity: member.identity,
          inCall: member.inCall
        }
        this.members = this.members.concat([bannedMember])
      }
      if (!this.showSections()) { this.banned = false }
      this.progress = ''
      this.selected = undefined
    }).catch((error: Error) => {
      console.error(`Member moderation failed: ${error.message}`)
      this.progress = 'failure'
    })
  }
}
