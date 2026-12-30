import notificationManager from '@ohos.notificationManager'
import { RegistrationStateStore } from '../platform/RegistrationState'
import { ConversationHistoryRepository } from '../platform/ConversationHistoryRepository'
import { HistoryThread, historyThreads } from '../core/ConversationHistory'
import { common, abilityAccessCtrl, Permissions } from '@kit.AbilityKit'
import window from '@ohos.window'
import { ClientState, ClientStore, notificationFor } from '../core/FullClient'
import { Action } from '../core/ClientAction'
import { ChatPane } from '../components/ChatPane'
import { PeoplePane } from '../components/PeoplePane'
import { ServicePane } from '../components/ServicePane'
import { ClientGateway, CLIENT_ORIGIN } from '../platform/ClientGateway'
import { DeviceIdentityVault } from '../platform/IdentityVault'
import { ControlledAccountAuthority } from '../platform/AccountAuthority'
import { confirmDevice } from '../platform/DeviceConfirmation'
import { CONTROLLED_REGISTRATION_ORIGIN } from '../platform/RegistrationProfile'
import { SignalSettingsView } from './SignalWorkspaceViews'
import { Conversations } from './Conversations'

@Component
export struct ClientShell {
  authority: ControlledAccountAuthority = new ControlledAccountAuthority()
  phoneRegistration: () => void = () => {}
  @State private ownNumber: string = ''
  @State private registered: string = ''
  @State private sessions: HistoryThread[] = []
  register: () => void = () => {}
  probe: () => void = () => {}
  @Prop summary: string = ''
  @Prop ok: boolean = false
  @Prop probing: boolean = false
  @State private state: ClientState = new ClientState()
  @State private page: string = 'chats'
  @State private target: string = ''
  @State private focusId: string = ''
  @State private busy: boolean = false
  @State private notice: string = ''
  @State private ready: boolean = false
  @State private locked: boolean = true
  @StorageLink('signalBackground') @Watch('watchBackground') inBackground: boolean = false
  private store: ClientStore | null = null
  private gateway: ClientGateway | null = null
  private epoch: number = 0
  private pendingDraft: Action | null = null
  private polling: boolean = false
  private nextPoll: number = 0
  private retryAt: number = 0
  private timer: number = -1
  private history: string[][] = []
  private owner(): string { return this.authority.currentAccount() || this.registered || 'local-guest' }

  aboutToAppear(): void {
    this.load()
    this.timer = setInterval(() => { this.tick() }, 1000)
  }

  aboutToDisappear(): void {
    this.epoch++
    this.store?.close()
    clearInterval(this.timer)
  }

  private watchBackground(): void {
    if (this.inBackground && this.state.settings.lock) this.locked = true
  }

  private async privacy(enabled: boolean): Promise<void> {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext
    const win = await window.getLastWindow(context)
    await win.setWindowPrivacyMode(enabled)
  }

  private async load(): Promise<void> {
    const token = ++this.epoch
    this.store?.close()
    this.ready = false
    this.locked = true
    this.notice = ''
    try {
      this.sessions = []
      this.ownNumber = ''
      if (CONTROLLED_REGISTRATION_ORIGIN && !this.authority.currentAccount()) {
        const record = await new RegistrationStateStore(CONTROLLED_REGISTRATION_ORIGIN).read()
        if (token !== this.epoch) return
        this.registered = record?.account?.uuid ?? ''
        this.ownNumber = record?.account?.number ?? ''
      } else this.registered = ''
      const owner = this.owner()
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext
      if (this.registered) {
        const snapshot = await new ConversationHistoryRepository(context.filesDir, this.registered).read()
        if (token !== this.epoch) return
        this.sessions = historyThreads(snapshot.messages, snapshot.preferences)
      }
      const identity = await new DeviceIdentityVault().read()
      const gateway = await ClientGateway.create(context.filesDir, owner, () =>
        token === this.epoch && owner === this.owner())
      if (token !== this.epoch) return
      const store = new ClientStore(owner, gateway, () => this.owner())
      this.store = store
      this.gateway = gateway
      let contacts = identity.owner === owner ? identity.contacts.slice() : []
      if (!CLIENT_ORIGIN) contacts = contacts.concat(['alice', 'bob', 'carol'])
      const loaded = await store.open(contacts)
      if (token !== this.epoch) return
      this.state = loaded
      gateway.setProxy(loaded.settings.proxy)
      if (loaded.settings.screen) {
        try { await this.privacy(true) } catch { this.notice = 'System screen protection unavailable' }
      }
      if (token !== this.epoch) return
      this.locked = loaded.settings.lock
      this.ready = true
    } catch (error) {
      if (token === this.epoch) this.notice = (error as Error).message || 'Unable to open workspace'
    }
  }

  private async unlock(): Promise<void> {
    if (this.busy) return
    const token = this.epoch
    this.busy = true
    try {
      if (await confirmDevice('unlock-' + this.state.owner + '-' + Date.now().toString()) &&
        this.epoch === token && this.owner() === this.state.owner && !this.inBackground) this.locked = false
    } catch { this.notice = 'Device verification unavailable' }
    finally { this.busy = false }
  }

  private async poll(): Promise<void> {
    if (this.polling || !this.gateway || !this.gateway.remote || Date.now() < this.nextPoll) return
    const token = this.epoch
    const revision = this.state.rev
    this.polling = true
    try {
      const event = await this.gateway.poll(this.state.cursor, revision)
      if (event && token === this.epoch && revision === this.state.rev && !this.busy) await this.sendAction(event)
    } catch {
      if (token === this.epoch) this.notice = 'Service unavailable. Retrying sync.'
    } finally {
      this.nextPoll = Date.now() + 5000
      this.polling = false
    }
  }

  private tick(): void {
    if (this.busy || !this.ready || this.inBackground || this.locked) return
    if (this.owner() !== this.state.owner) {
      this.history = []
      this.page = 'chats'
      this.target = ''
      this.load()
      return
    }
    const now = Date.now()
    if (this.retryAt > now) return
    const s = this.state
    if (s.settings.notifications.some(r => r.muteUntil > 0 && r.muteUntil <= now) ||
      s.people.stories.some(story => story.expires <= now) || (s.settings.backupDue > 0 && s.settings.backupDue <= now) ||
      s.chats.messages.some(m => m.expiresAt > 0 && m.expiresAt <= now)) {
      this.sendAction(new Action('tick'))
      return
    }
    const due = s.chats.scheduled.find(m => m.status === 'pending' && m.due <= now)
    if (!due) this.poll()
    if (due) this.sendAction(new Action('chat.schedule.sent', due.thread, due.id, due.body, due.media))
  }

  private async pinStep(action: string, pin: string): Promise<void> {
    const owner = this.state.owner
    if (owner !== this.authority.currentAccount() || !/^[0-9]{4,64}$/.test(pin)) throw new Error('Sign in and enter a numeric PIN of at least four digits')
    const challenge = await this.authority.begin(action, owner, '')
    const proof = await this.authority.prove(challenge, pin)
    if (!proof || this.locked || this.owner() !== owner) throw new Error('Verification cancelled')
    const result = await this.authority.finish(challenge, proof)
    if (!result.accepted || result.account !== owner || result.challengeId !== challenge.id) throw new Error('PIN verification failed')
  }

  private async notifyPeer(a: Action, rev: number, owner: string): Promise<void> {
    if (!this.notice || (a.kind !== 'chat.receive' && a.kind !== 'people.story.peer')) return
    const rule = this.state.settings.notifications.find(item => item.thread === a.target)
    if (rule?.sound === 'Silent') return
    try {
      if (!await notificationManager.isNotificationEnabled() || this.owner() !== owner ||
        this.state.rev !== rev || !notificationFor(this.state, a, Date.now())) return
      const request: notificationManager.NotificationRequest = {
        id: rev % 2147483647, notificationSlotType: notificationManager.SlotType.SOCIAL_COMMUNICATION,
        content: { notificationContentType: notificationManager.ContentType.NOTIFICATION_CONTENT_BASIC_TEXT,
          normal: { title: 'Signal', text: a.kind === 'chat.receive' ? 'New message' : 'New story' } }
      }
      if (rule && rule.sound !== 'Default') request.sound = rule.sound
      await notificationManager.publish(request)
    } catch { this.notice = 'System notification unavailable' }
  }

  private async sendAction(a: Action): Promise<boolean> {
    if (this.busy && a.kind === 'chat.draft' && this.ready && !this.locked && this.owner() === this.state.owner) {
      this.pendingDraft = a
      return true
    }
    if (!this.store || this.busy || this.locked || this.inBackground || !this.ready || this.state.owner !== this.owner()) return false
    const token = this.epoch
    this.busy = true
    this.notice = ''
    try {
      if (a.kind === 'settings.pin.change') {
        if (this.authority.hasWorkspacePin()) await this.pinStep('verifyCode', a.text)
        await this.pinStep('enablePin', a.extra)
        this.state = await this.store.run(new Action('settings.pin.changed', '', '', '', '', 1))
        this.notice = 'PIN updated'
        return true
      }
      let command = a
      if (a.kind === 'call.connect' || (a.kind === 'call.video' && this.state.calls.live.phase === 'active' && !this.state.calls.live.video)) {
        const context = this.getUIContext().getHostContext() as common.UIAbilityContext
        const permissions: Permissions[] = ['ohos.permission.MICROPHONE']
        if (this.state.calls.live.video || a.kind === 'call.video') permissions.push('ohos.permission.CAMERA')
        const grant = await abilityAccessCtrl.createAtManager().requestPermissionsFromUser(context, permissions)
        if (grant.authResults.length !== permissions.length || grant.authResults.some((result: number) => result !== 0) ||
          token !== this.epoch || this.locked || this.inBackground) throw new Error('Call permission unavailable')
        command = new Action(a.kind, a.target, a.id, a.text, a.extra, 1, a.items)
      }
      if (a.kind === 'call.link.create' && this.gateway?.remote) {
        command = await this.gateway.prepareLink(a, this.state.rev + 1)
        if (token !== this.epoch || this.locked || this.inBackground) throw new Error('Call request cancelled')
      }
      if (this.gateway && !this.gateway.remote && ['chat.send', 'chat.receive', 'chat.download'].includes(a.kind)) {
        command = await this.gateway.files.prepare(a, this.state)
        if (token !== this.epoch || this.locked || this.inBackground) throw new Error('Attachment cancelled')
      }
      let next = await this.store.run(command)
      if (this.gateway && !this.gateway.remote && ['chat.send', 'chat.receive', 'chat.download', 'settings.media.clear',
        'chat.delete', 'chat.batch.delete', 'chat.delete.me', 'chat.delete.all', 'tick'].includes(a.kind)) {
        try { this.gateway.files.collect(next) } catch { this.notice = 'Some cached files could not be removed' }
      }
      if (a.kind === 'call.connect' && next.remote && this.epoch === token) {
        next = await this.store.run(new Action('call.connected', a.target))
      }
      if (token !== this.epoch || next.owner !== this.owner()) return false
      const change = next.settings.screen !== this.state.settings.screen
      this.state = next
      const input = a.kind === 'event.apply' ? new Action(a.items[0], a.target) : a
      this.notice = notificationFor(next, input, Date.now())
      if (input.kind !== 'chat.receive' || next.chats.messages.some(m => m.id === a.id && m.thread === a.target)) {
        this.notifyPeer(input, next.rev, next.owner)
      }
      this.gateway?.setProxy(next.settings.proxy)
      if (change) {
        try { await this.privacy(next.settings.screen) } catch { this.notice = 'System screen protection unavailable' }
      }
      if (a.kind === 'backup.save') this.notice = 'Encrypted workspace backup saved'
      if (a.kind === 'backup.restore') this.notice = 'Conversations restored'
      return true
    } catch (error) {
      try { this.gateway?.files.rollback() } catch { this.notice = 'Staged file cleanup failed' }
      if (a.kind === 'tick' || a.kind === 'chat.schedule.sent') this.retryAt = Date.now() + 30000
      if (token === this.epoch) this.notice = (error as Error).message || 'Update failed'
      return false
    } finally {
      this.busy = false
      const queued = this.pendingDraft
      this.pendingDraft = null
      if (queued && token === this.epoch) this.sendAction(queued)
    }
  }

  private go(page: string, target: string, focus: string): void {
    if (this.busy) return
    if (page === 'thread' && !this.state.chats.threads.some(t => t.id === target)) {
      const contact = this.state.people.contacts.find(c => c.id === target && !c.blocked)
      const group = this.state.people.groups.find(g => g.id === target && !g.blocked && g.members.includes(this.state.owner))
      const title = contact ? contact.nickname || contact.name : group ? group.title : target === 'self' ? 'Note to Self' : ''
      if (title) this.sendAction(new Action('chat.ensure', target, '', title)).then((ok: boolean) => {
        if (ok) this.go(page, target, focus)
      })
      return
    }
    if (['chats', 'calls', 'stories'].includes(page)) this.history = []
    else if (page !== this.page || target !== this.target) this.history.push([this.page, this.target, this.focusId])
    this.notice = ''
    this.target = target
    this.focusId = focus
    this.page = page
  }

  private back(): void {
    if (this.busy) return
    const last = this.history.pop() ?? ['chats', '', '']
    this.page = last[0]
    this.target = last[1]
    this.focusId = last[2]
    this.notice = ''
  }

  @Builder
  pane() {
    if (this.page === 'identity') {
      SignalSettingsView({ authority: this.authority, probeSummary: this.summary, probeOk: this.ok,
        probeBusy: this.probing, onRunProbe: this.probe, onBack: () => { this.back(); this.load() } })
    } else if (this.page === 'legacy' && CONTROLLED_REGISTRATION_ORIGIN) {
      Conversations({ expectedAccount: this.registered, initialDestination: this.target,
        onBack: () => { this.back(); this.load() } })
    } else if (this.page === 'chats' || this.page === 'thread') {
      ChatPane({ lookup: async (url: string) => this.gateway ? await this.gateway.preview(url, this.state.rev) : '',
        state: this.state, page: this.page, target: this.target, focusId: this.focusId, busy: this.busy,
        send: (a: Action) => this.sendAction(a), go: (p: string, t: string, f: string) => this.go(p, t, f) })
    } else if (['contacts', 'group', 'stories', 'profile', 'appearance'].includes(this.page)) {
      PeoplePane({ ownNumber: this.ownNumber, state: this.state, page: this.page, target: this.target, focusId: this.focusId, busy: this.busy,
        send: (a: Action) => this.sendAction(a), go: (p: string, t: string, f: string) => this.go(p, t, f) })
    } else {
      ServicePane({ state: this.state, page: this.page, target: this.target, focusId: this.focusId, busy: this.busy,
        send: (a: Action) => this.sendAction(a), go: (p: string, t: string, f: string) => this.go(p, t, f) })
    }
  }

  @Builder
  tab(label: string, route: string) {
    Button(label).layoutWeight(1).backgroundColor(this.page === route ? '#DFEBFF' : '#FFFFFF')
      .fontColor(this.page === route ? '#174BAE' : '#475569').fontSize(15)
      .onClick(() => this.go(route, '', ''))
  }

  build() {
    Column() {
      if (this.notice && !this.inBackground) {
        Text(this.notice).fontColor('#803A11').backgroundColor('#FFF3E5').width('100%').padding(10)
          .onClick(() => { this.notice = '' })
      }
      if (!this.ready || this.locked || (this.inBackground && this.state.settings.screen)) {
        Blank()
        Text('Signal').fontSize(28).fontWeight(FontWeight.Bold).fontColor('#215BCC').margin(12)
        if (!this.inBackground && this.ready) {
          Button('Unlock').enabled(!this.busy).onClick(() => this.unlock())
        } else if (this.notice) {
          Button('Retry').onClick(() => this.load())
        }
        Blank()
      } else {
        Row({ space: 8 }) {
          if (!['chats', 'calls', 'stories'].includes(this.page)) {
            Button('Back').fontSize(14).onClick(() => this.back())
          }
          Column() {
            Text('Signal').id('signal-brand').fontSize(22).fontWeight(FontWeight.Bold).fontColor('#18376C')
            Text(this.state.remote ? 'Connected service' : 'Local workspace').fontSize(11).fontColor('#576579')
          }.alignItems(HorizontalAlign.Start).layoutWeight(1)
          Button('People').fontSize(14).onClick(() => this.go('contacts', '', ''))
          Button('Settings').id('sig-settings-open').fontSize(14).onClick(() => this.go('settings', '', ''))
        }.width('100%').padding(10)
        if (this.page === 'chats' && CONTROLLED_REGISTRATION_ORIGIN && !this.authority.currentAccount()) {
          Scroll() {
            Row({ space: 8 }) {
              Button('Test registration').id('signal-registration-open').onClick(() => this.phoneRegistration())
              Button('Encrypted chats').id('signal-chats-open').onClick(() => this.go('legacy', '', ''))
              ForEach(this.sessions, (row: HistoryThread) => {
                Button(row.title + ' · ' + row.unread.toString()).onClick(() => this.go('legacy', row.destination, ''))
              }, (row: HistoryThread) => row.destination)
            }
          }.scrollable(ScrollDirection.Horizontal).width('100%').height(46)
        }
        if (this.page === 'settings') {
          Row({ space: 8 }) {
            Button('Account security').fontSize(13).onClick(() => this.go('identity', '', ''))
            Button('Register').id('sig-reg-open').fontSize(13).onClick(() => this.register())
            if (this.registered) {
              Button('Sessions').fontSize(13).onClick(() => this.go('legacy', '', ''))
            }
          }.padding(6)
        }
        Divider().color('#E4E9F2')
        Column() {
          ForEach([this.page + ':' + this.target], (key: string) => {
            this.pane()
          }, (key: string) => key)
        }.width('100%').layoutWeight(1)
        Divider().color('#E4E9F2')
        Row({ space: 6 }) {
          this.tab('Chats', 'chats')
          this.tab('Calls', 'calls')
          this.tab('Stories', 'stories')
        }.width('100%').padding(8)
      }
    }.width('100%').height('100%').backgroundColor('#FFFFFF')
  }
}

