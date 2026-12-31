export interface SelfHostedUser {
  id: number
  name: string
  username: string
  roles: string
  firstName: string
  lastName: string
  nickname: string
  email: string
  website: string
  biography: string
  avatarUrl?: string
}

@ObservedV2
export class SelfHostedUsersPageViewModel {
  @Trace state: string = 'loading'
  @Trace users: SelfHostedUser[] = []
  @Trace selected: SelfHostedUser | undefined = undefined
  @Trace online: boolean = true

  load(): void {
    if (!this.online) {
      this.state = 'offline'
      return
    }
    this.state = 'loading'
    // TODO(data-layer): Android currently creates these sample users after a one-second delay.
    setTimeout(() => {
      const users: SelfHostedUser[] = []
      for (let i = 0; i < 75; i++) {
        users.push({ id: i, name: `Sample User${i}`,
          username: i % 3 === 1 ? '@sampleUserWithALongUserName' : '@sampleUser',
          roles: i % 3 === 0 ? 'Administrator' : (i % 3 === 1 ? 'Contributor' : 'Contributor, Editor, Subscriber'),
          firstName: 'Sample', lastName: 'User', nickname: 'User nickname', email: 'email@example.com',
          website: 'example.com', biography: 'User description' })
      }
      this.users = users
      this.state = users.length ? 'list' : 'empty'
    }, 1000)
  }

  select(user: SelfHostedUser): void { this.selected = user; this.state = 'detail' }
  openAvatar(): void { if (this.selected && this.selected.avatarUrl) { this.state = 'avatar' } }
  back(): boolean {
    if (this.state === 'avatar') { this.state = 'detail'; return true }
    if (this.state === 'detail') { this.state = 'list'; return true }
    return false
  }
}
