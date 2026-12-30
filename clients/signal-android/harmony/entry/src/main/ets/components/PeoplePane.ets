import { common } from '@kit.AbilityKit'
import picker from '@ohos.file.picker'
import { Action } from '../core/ClientAction'
import { ClientState } from '../core/FullClient'
import { Contact, Group, Story, StoryList, PublicProfile, visibleStories, storyVisibleTo, groupMedia, peopleAppearance, publicProfile } from '../core/People'
import { ChatMessage } from '../core/Chats'
import { PeopleMedia } from '../platform/PeopleMedia'
import { pickQrText } from '../platform/ClientQr'

@Component
export struct PeoplePane {
  @Prop state: ClientState = new ClientState()
  @Prop page: string = ''
  @Prop target: string = ''
  @Prop focusId: string = ''
  @Prop busy: boolean = false
  @Prop ownNumber: string = ''
  send: (a: Action) => Promise<boolean> = async () => false
  go: (page: string, target: string, focusId: string) => void = () => {}

  @State private selected: string[] = []
  @State private title: string = ''
  @State private nickname: string = ''
  @State private note: string = ''
  @State private compare: string = ''
  @State private shareTarget: string = ''
  @State private memberId: string = ''
  @State private inviteInput: string = ''
  @State private storyText: string = ''
  @State private storyMedia: string = ''
  @State private audience: string = 'my'
  @State private audienceTarget: string = ''
  @State private viewerId: string = ''
  @State private reply: string = ''
  @State private paused: boolean = false
  @State private progress: number = 0
  @State private profileName: string = ''
  @State private bio: string = ''
  @State private avatarText: string = ''
  @State private avatarColor: string = '#315A4E'
  @State private wallpaper: string = '#F5F5F0'
  @State private themeColor: string = '#315A4E'
  @State private notice: string = ''
  @State private lookupPeer: string = ''
  @State private localBusy: boolean = false
  private generation: number = 0
  private timer: number = -1

  aboutToAppear(): void {
    this.syncFields()
    this.timer = setInterval(() => { if (this.viewerId && !this.paused) this.progress = Math.min(100, this.progress + 1) }, 200)
  }

  aboutToDisappear(): void { this.generation++; clearInterval(this.timer) }

  private syncFields(): void {
    const c = this.currentContact()
    this.nickname = c ? c.nickname : ''
    this.note = c ? c.note : ''
    this.profileName = this.state.people.profileName
    this.bio = this.state.people.bio
    this.avatarText = this.state.people.avatarText
    this.avatarColor = this.state.people.avatarColor
    const appearance = peopleAppearance(this.state, this.target)
    this.wallpaper = appearance.wallpaper
    this.themeColor = appearance.color
  }

  private currentContact(): Contact | null {
    for (const c of this.state.people.contacts) if (c.id === this.target) return c
    return null
  }

  private currentGroup(): Group | null {
    for (const g of this.state.people.groups) if (g.id === this.target) return g
    return null
  }

  private currentStory(): Story | null {
    for (const item of this.state.people.stories) if (item.id === this.viewerId) return item
    return null
  }

  private isAdmin(g: Group): boolean { return g.admins.indexOf(this.state.owner) >= 0 }

  private toggle(id: string): void {
    const next = this.selected.slice()
    const at = next.indexOf(id)
    if (at >= 0) next.splice(at, 1)
    else next.push(id)
    this.selected = next
  }

  private async act(a: Action): Promise<boolean> {
    if (this.busy || this.localBusy) return false
    const generation = ++this.generation
    const route = this.page + ':' + this.target
    this.localBusy = true
    try {
      const success = await this.send(a)
      if (generation === this.generation && route === this.page + ':' + this.target) {
        this.notice = success ? '' : 'Action could not be saved.'
      }
      return success
    } catch (error) {
      if (generation === this.generation) this.notice = 'Action could not be saved.'
      return false
    } finally {
      if (generation === this.generation) this.localBusy = false
    }
  }

  private async pickPhoto(forAvatar: boolean): Promise<void> {
    if (this.busy || this.localBusy) return
    const generation = ++this.generation
    const owner = this.state.owner
    this.localBusy = true
    try {
      const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext
      const options = new picker.DocumentSelectOptions()
      options.maxSelectNumber = 1
      const uris = await new picker.DocumentViewPicker(ctx).select(options)
      if (generation !== this.generation || owner !== this.state.owner || uris.length === 0) return
      const media = new PeopleMedia(ctx.filesDir, owner)
      const localUri = await media.copyPhoto(uris[0])
      if (generation !== this.generation || owner !== this.state.owner) return
      if (forAvatar) await this.send(new Action('people.profile.avatar', '', 'photo', '', localUri))
      else this.storyMedia = localUri
    } catch (error) {
      if (generation === this.generation) this.notice = 'Photo selection unavailable.'
    } finally {
      if (generation === this.generation) this.localBusy = false
    }
  }

  private async scanQr(destination: string): Promise<void> {
    if (this.busy || this.localBusy) return
    const generation = ++this.generation
    const owner = this.state.owner
    const route = this.page + ':' + this.target
    this.localBusy = true
    try {
      const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext
      const value = await pickQrText(ctx)
      if (generation !== this.generation || owner !== this.state.owner || route !== this.page + ':' + this.target || !value) return
      if (destination === 'safety') this.compare = value
      else this.inviteInput = value
      this.notice = 'QR payload read. Review and confirm the action.'
    } catch (error) {
      if (generation === this.generation) this.notice = 'Could not read a QR code from the selected image.'
    } finally {
      if (generation === this.generation) this.localBusy = false
    }
  }

  private openStory(id: string): void {
    this.viewerId = id
    this.progress = 0
    this.paused = false
    this.reply = ''
    this.act(new Action('people.story.view', id))
  }

  private async publish(): Promise<void> {
    const text = this.storyText
    const media = this.storyMedia
    if (await this.act(new Action('people.story.publish', this.audienceTarget, this.audience, text, media))) {
      if (this.storyText === text) this.storyText = ''
      if (this.storyMedia === media) this.storyMedia = ''
    }
  }

  private async createGroup(): Promise<void> {
    const title = this.title
    const members = this.selected.slice()
    if (await this.act(new Action('people.group.create', '', '', title, '', 0, members))) {
      if (this.title === title) this.title = ''
      this.selected = []
    }
  }

  private async createStoryList(): Promise<void> {
    const title = this.title
    const members = this.selected.slice()
    if (await this.act(new Action('people.story.list.create', '', '', title, '', 0, members))) {
      if (this.title === title) this.title = ''
      this.selected = []
    }
  }

  private async sendStoryReply(id: string): Promise<void> {
    const text = this.reply
    if (await this.act(new Action('people.story.reply', id, '', text)) && this.reply === text) this.reply = ''
  }

  @Builder private contactPicker(): void {
    ForEach(this.state.people.contacts, (c: Contact) => {
      if (!c.blocked) {
        Row() {
          Text(this.selected.indexOf(c.id) >= 0 ? '☑ ' + (c.nickname || c.name) : '□ ' + (c.nickname || c.name)).fontSize(16)
        }.width('100%').padding(8).onClick(() => this.toggle(c.id))
      }
    }, (c: Contact) => c.id + ":" + this.state.rev.toString())
  }

  @Builder private contactsPage(): void {
    Column({ space: 10 }) {
      Text('Contacts and recipients').fontSize(22).fontWeight(FontWeight.Bold)
      if (this.state.remote) Text('Controlled peer actions are unavailable in remote mode.').fontColor(Color.Gray)
      ForEach(this.state.people.contacts, (c: Contact) => {
        Row({ space: 8 }) {
          Text(c.nickname || c.name).fontSize(17).layoutWeight(1)
          if (c.verified) Text('Verified').fontColor(Color.Green)
          if (c.blocked) Text('Blocked').fontColor(Color.Red)
          Button('Details').onClick(() => this.go('contacts', c.id, ''))
          Button('Chat').onClick(() => this.go('thread', c.id, ''))
        }.width('100%')
      }, (c: Contact) => c.id + ":" + this.state.rev.toString())
      Text('Create group').fontSize(18).fontWeight(FontWeight.Bold)
      TextInput({ placeholder: 'Group name', text: this.title }).onChange((v: string) => this.title = v)
      this.contactPicker()
      Button('Create group').enabled(!this.busy && !this.localBusy && !!this.title.trim())
        .onClick(() => this.createGroup())
      Text('Groups').fontSize(18).fontWeight(FontWeight.Bold)
      ForEach(this.state.people.groups, (g: Group) => {
        if (g.members.indexOf(this.state.owner) >= 0 && !g.blocked) {
          Row() {
            Text(g.title).layoutWeight(1)
            Button('Info').onClick(() => this.go('group', g.id, ''))
            Button('Chat').onClick(() => this.go('thread', g.id, ''))
          }.width('100%')
        }
      }, (g: Group) => g.id + ":" + this.state.rev.toString())
      if (!this.state.remote) {
        Text('Controlled public profile lookup').fontSize(18).fontWeight(FontWeight.Bold)
        TextInput({ placeholder: 'Known viewer ID', text: this.lookupPeer }).onChange((v: string) => this.lookupPeer = v)
        if (publicProfile(this.state, this.lookupPeer, this.ownNumber)) {
          this.publicProfileView(publicProfile(this.state, this.lookupPeer, this.ownNumber)!)
        } else if (this.lookupPeer) Text('Profile unavailable to this viewer')
      }
      Text('Blocked users and groups').fontSize(18).fontWeight(FontWeight.Bold)
      ForEach(this.state.people.contacts, (c: Contact) => {
        if (c.blocked) Row() { Text(c.nickname || c.name).layoutWeight(1); Button('Unblock').onClick(() => this.act(new Action('people.unblock', c.id))) }
      }, (c: Contact) => c.id + ":" + this.state.rev.toString())
      ForEach(this.state.people.groups, (g: Group) => {
        if (g.blocked) Row() { Text(g.title).layoutWeight(1); Button('Unblock').onClick(() => this.act(new Action('people.unblock', g.id))) }
      }, (g: Group) => g.id + ":" + this.state.rev.toString())
    }.width('100%')
  }

  @Builder private publicProfileView(profile: PublicProfile): void {
    Column({ space: 4 }) {
      Text(profile.name || 'No public name').fontSize(18)
      Text(profile.bio)
      Text(profile.avatarText || '●').fontSize(36).fontColor(profile.avatarColor)
      if (profile.badge) Text('Donor badge')
      Text(profile.number ? 'Number: ' + profile.number : 'Number hidden or unavailable')
    }.width('100%')
  }

  @Builder private contactDetails(c: Contact): void {
    Column({ space: 8 }) {
      Text(c.name).fontSize(22).fontWeight(FontWeight.Bold)
      TextInput({ placeholder: 'Nickname', text: this.nickname }).onChange((v: string) => this.nickname = v)
      TextArea({ placeholder: 'Private note, stored on this device only', text: this.note }).onChange((v: string) => this.note = v)
      Button('Save nickname and private note').onClick(() => this.act(new Action('people.contact.edit', c.id, '', this.nickname, this.note)))
      Text('Controlled local safety identifier: ' + c.safety).fontSize(12)
      QRCode(c.safety).width(160).height(160)
      Text('Enter the exact payload read from the other device’s QR code.').fontSize(12)
      Button('Scan safety QR image').enabled(!this.busy && !this.localBusy).onClick(() => this.scanQr('safety'))
      TextInput({ placeholder: 'Scanned QR payload', text: this.compare }).onChange((v: string) => this.compare = v)
      Button('Compare exact payload').onClick(() => this.act(new Action('people.contact.compare', c.id, '', this.compare)))
      Text(c.comparison === 'mismatch' ? 'Safety number does not match' : c.comparison === 'match' ? 'Safety number matches' : 'Not compared')
      Button('Confirm verification').enabled(c.comparison === 'match').onClick(() => this.act(new Action('people.contact.verify', c.id)))
      if (c.verified) Text('Verified').fontColor(Color.Green)
      Button(c.blocked ? 'Unblock' : 'Block').onClick(() => this.act(new Action(c.blocked ? 'people.unblock' : 'people.block', c.id)))
      Text('Share public contact card').fontSize(18)
      TextInput({ placeholder: 'Recipient ID', text: this.shareTarget }).onChange((v: string) => this.shareTarget = v)
      Button('Send contact card').onClick(() => this.act(new Action('people.contact.share', c.id, this.shareTarget)))
      Button('Open conversation').onClick(() => this.go('thread', c.id, ''))
    }.width('100%')
  }

  @Builder private groupPage(g: Group): void {
    Column({ space: 8 }) {
      Text(g.title).fontSize(22).fontWeight(FontWeight.Bold)
      Text('Members: ' + g.members.join(', '))
      Text('Administrators: ' + g.admins.join(', '))
      Button('Open group chat').onClick(() => this.go('thread', g.id, ''))
      Text('Shared media').fontSize(18).fontWeight(FontWeight.Bold)
      Grid() {
        ForEach(groupMedia(this.state, g.id, Date.now()), (message: ChatMessage) => {
          GridItem() {
            Image(message.media).width('100%').height(96).objectFit(ImageFit.Cover)
          }
        }, (message: ChatMessage) => message.id + ':' + this.state.rev.toString())
      }.columnsTemplate('1fr 1fr 1fr').width('100%')
      if (this.isAdmin(g)) {
        Text('Member management').fontSize(18).fontWeight(FontWeight.Bold)
        TextInput({ placeholder: 'Contact ID', text: this.memberId }).onChange((v: string) => this.memberId = v)
        Row({ space: 5 }) {
          Button('Add').onClick(() => this.act(new Action('people.group.add', g.id, this.memberId)))
          Button('Remove').onClick(() => this.act(new Action('people.group.remove', g.id, this.memberId)))
        }
        Row({ space: 5 }) {
          Button('Make admin').onClick(() => this.act(new Action('people.group.promote', g.id, this.memberId)))
          Button('Remove admin').onClick(() => this.act(new Action('people.group.demote', g.id, this.memberId)))
        }
        Text('Invite link: ' + (g.inviteEnabled ? g.inviteToken : 'Off')).fontSize(12)
        Row({ space: 5 }) {
          Button('Enable/reset').onClick(() => this.act(new Action(g.inviteEnabled ? 'people.group.reset' : 'people.group.invite', g.id)))
          Button('Revoke').onClick(() => this.act(new Action('people.group.revoke', g.id)))
        }
        Button(g.approval ? 'Approval required: on' : 'Approval required: off')
          .onClick(() => this.act(new Action('people.group.approval', g.id, '', '', '', g.approval ? 0 : 1)))
        Button(g.announcement ? 'Admins only: on' : 'Admins only: off')
          .onClick(() => this.act(new Action('people.group.announcement', g.id, '', '', '', g.announcement ? 0 : 1)))
        Text('Pending requests').fontSize(18).fontWeight(FontWeight.Bold)
        ForEach(g.pending, (id: string) => {
          Row({ space: 5 }) {
            Text(id).layoutWeight(1)
            Button('Approve').onClick(() => this.act(new Action('people.group.approve', g.id, id)))
            Button('Reject').onClick(() => this.act(new Action('people.group.reject', g.id, id)))
          }
        }, (id: string) => id + ":" + this.state.rev.toString())
      }
      if (!this.state.remote) {
        Text('Controlled peer request').fontColor(Color.Gray)
        TextInput({ placeholder: 'Peer ID', text: this.memberId }).onChange((v: string) => this.memberId = v)
        TextInput({ placeholder: 'Invite token', text: this.inviteInput }).onChange((v: string) => this.inviteInput = v)
        Button('Scan invite QR image').enabled(!this.busy && !this.localBusy).onClick(() => this.scanQr('invite'))
        Button('Submit peer request').onClick(() => this.act(new Action('people.group.request', g.id, this.memberId, '', this.inviteInput)))
      }
      Button('Leave group').onClick(() => this.act(new Action('people.group.leave', g.id)))
      Button('Block group').onClick(() => this.act(new Action('people.block', g.id)))
    }.width('100%')
  }

  @Builder private storyViewer(item: Story): void {
    Column({ space: 8 }) {
      Text('Story by ' + item.author).fontSize(20)
      Progress({ value: this.progress, total: 100, type: ProgressType.Linear }).width('100%')
      Button(this.paused ? 'Resume' : 'Pause').onClick(() => this.paused = !this.paused)
      Text(item.body)
      if (item.media) Image(item.media).width('100%').height(180).objectFit(ImageFit.Contain)
      if (item.author === this.state.owner) {
        Text('Views: ' + item.views.join(', '))
      } else {
        TextInput({ placeholder: 'Reply', text: this.reply }).onChange((v: string) => this.reply = v)
        Button('Reply in chat').onClick(() => this.sendStoryReply(item.id))
        Button('React ❤️').onClick(() => this.act(new Action('people.story.react', item.id, '', '❤️')))
      }
      Button('Close viewer').onClick(() => this.viewerId = '')
    }.width('100%')
  }

  @Builder private storiesPage(): void {
    Column({ space: 8 }) {
      Text('Stories').fontSize(22).fontWeight(FontWeight.Bold)
      if (this.currentStory()) {
        if (storyVisibleTo(this.state, this.currentStory()!, this.state.owner, Date.now())) this.storyViewer(this.currentStory()!)
        else Button('Story unavailable').onClick(() => this.viewerId = '')
      } else {
        Text('Compose a story').fontSize(18)
        TextArea({ placeholder: 'Your story', text: this.storyText }).onChange((v: string) => this.storyText = v)
        Button(this.storyMedia ? 'Photo selected' : 'Choose photo').onClick(() => this.pickPhoto(false))
        Row({ space: 5 }) {
          Button('My Story').onClick(() => { this.audience = 'my'; this.audienceTarget = '' })
          Button('Group').onClick(() => this.audience = 'group')
          Button('Private').onClick(() => this.audience = 'private')
        }
        Text('Audience: ' + this.audience + (this.audienceTarget ? ' / ' + this.audienceTarget : ''))
        if (this.audience === 'group') {
          ForEach(this.state.people.groups, (g: Group) => {
            if (g.members.indexOf(this.state.owner) >= 0 && !g.blocked) Button(g.title).onClick(() => this.audienceTarget = g.id)
          }, (g: Group) => g.id + ":" + this.state.rev.toString())
        }
        if (this.audience === 'private') {
          ForEach(this.state.people.storyLists, (list: StoryList) => { Button(list.title).onClick(() => this.audienceTarget = list.id) }, (list: StoryList) => list.id + ":" + this.state.rev.toString())
        }
        Button('Publish story').enabled(!this.busy && !this.localBusy && (!!this.storyText.trim() || !!this.storyMedia))
          .onClick(() => this.publish())
        Text('Private story audience').fontSize(18).fontWeight(FontWeight.Bold)
        TextInput({ placeholder: 'List name', text: this.title }).onChange((v: string) => this.title = v)
        this.contactPicker()
        Button('Create private list').onClick(() => this.createStoryList())
        Text('Story privacy and reminders').fontSize(18).fontWeight(FontWeight.Bold)
        ForEach(this.state.people.contacts, (c: Contact) => {
          Row({ space: 4 }) {
            Text(c.nickname || c.name).layoutWeight(1)
            Button(this.state.people.storyExcluded.indexOf(c.id) >= 0 ? 'Include' : 'Exclude')
              .onClick(() => this.act(new Action('people.story.exclude', c.id, '', '', '', this.state.people.storyExcluded.indexOf(c.id) >= 0 ? 0 : 1)))
            Button(c.hiddenStory ? 'Show' : 'Hide').onClick(() => this.act(new Action('people.story.hide', c.id, '', '', '', c.hiddenStory ? 0 : 1)))
            Button(c.mutedStory ? 'Unmute' : 'Mute').onClick(() => this.act(new Action('people.story.mute', c.id, '', '', '', c.mutedStory ? 0 : 1)))
          }.width('100%')
        }, (c: Contact) => c.id + ":" + this.state.rev.toString())
        Text('Visible stories').fontSize(18).fontWeight(FontWeight.Bold)
        ForEach(visibleStories(this.state, Date.now()), (item: Story) => {
          Button(item.author + ': ' + (item.body || 'Photo')).onClick(() => this.openStory(item.id))
        }, (item: Story) => item.id + ":" + this.state.rev.toString())
        if (!this.state.remote) {
          Text('Controlled peer story and view').fontColor(Color.Gray)
          TextInput({ placeholder: 'Peer ID', text: this.memberId }).onChange((v: string) => this.memberId = v)
          Button('Create peer story').onClick(() => this.act(new Action('people.story.peer', this.memberId, '', this.storyText, this.storyMedia)))
          TextInput({ placeholder: 'Story ID for peer view', text: this.inviteInput }).onChange((v: string) => this.inviteInput = v)
          Button('Record peer view').onClick(() => this.act(new Action('people.story.peer.view', this.inviteInput, this.memberId)))
        }
      }
    }.width('100%')
  }

  @Builder private profilePage(): void {
    Column({ space: 8 }) {
      Text('Profile').fontSize(22).fontWeight(FontWeight.Bold)
      TextInput({ placeholder: 'Name', text: this.profileName }).onChange((v: string) => this.profileName = v)
      TextArea({ placeholder: 'Bio', text: this.bio }).onChange((v: string) => this.bio = v)
      Button('Save profile').onClick(() => this.act(new Action('people.profile.save', '', '', this.profileName, this.bio)))
      Text('Avatar').fontSize(18)
      if (this.state.people.avatarKind === 'photo' && this.state.people.avatarPhoto) {
        Image(this.state.people.avatarPhoto).width(96).height(96)
      } else {
        Text(this.state.people.avatarText || '●').fontSize(42).fontColor(this.state.people.avatarColor)
      }
      TextInput({ placeholder: 'Avatar characters', text: this.avatarText }).onChange((v: string) => this.avatarText = v)
      TextInput({ placeholder: 'Avatar color #RRGGBB', text: this.avatarColor }).onChange((v: string) => this.avatarColor = v)
      Button('Save builder avatar').onClick(() => this.act(new Action('people.profile.avatar', '', 'builder', this.avatarText, this.avatarColor)))
      Button('Choose avatar photo').onClick(() => this.pickPhoto(true))
      if (this.state.people.badgeOwned) Button(this.state.people.badgeShown ? 'Hide donor badge' : 'Show donor badge')
        .onClick(() => this.act(new Action('people.profile.badge', '', '', '', '', this.state.people.badgeShown ? 0 : 1)))
      if (this.state.people.badgeShown && this.state.people.badgeOwned) Text('Donor badge').fontColor(Color.Orange)
    }.width('100%')
  }

  @Builder private appearancePage(): void {
    Column({ space: 8 }) {
      Text(this.target ? 'Chat appearance' : 'Global appearance').fontSize(22).fontWeight(FontWeight.Bold)
      TextInput({ placeholder: 'Wallpaper color #RRGGBB', text: this.wallpaper }).onChange((v: string) => this.wallpaper = v)
      TextInput({ placeholder: 'Theme color #RRGGBB', text: this.themeColor }).onChange((v: string) => this.themeColor = v)
      Row() { Text('Preview').fontColor(this.themeColor).backgroundColor(this.wallpaper).padding(16) }
      Button('Save appearance').onClick(() => this.act(new Action(this.target ? 'people.appearance.chat' : 'people.appearance.global', this.target, '', this.wallpaper, this.themeColor)))
    }.width('100%')
  }

  build(): void {
    Scroll() {
      Column({ space: 8 }) {
        if (this.notice) Text(this.notice).fontColor(Color.Red)
        if (this.page === 'contacts') {
          if (this.currentContact()) this.contactDetails(this.currentContact()!)
          else this.contactsPage()
        } else if (this.page === 'group') {
          if (this.currentGroup() && this.currentGroup()!.members.indexOf(this.state.owner) >= 0 && !this.currentGroup()!.blocked) this.groupPage(this.currentGroup()!)
          else Text('Group unavailable')
        } else if (this.page === 'stories') this.storiesPage()
        else if (this.page === 'profile') this.profilePage()
        else if (this.page === 'appearance') this.appearancePage()
      }.width('100%').padding(16)
    }.width('100%').height('100%')
  }
}

