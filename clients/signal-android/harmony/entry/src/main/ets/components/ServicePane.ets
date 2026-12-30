import notificationManager from '@ohos.notificationManager'
import { common } from '@kit.AbilityKit'
import { chatStorage } from '../platform/ChatFiles'
import { pickQrText } from '../platform/ClientQr'
import { Action } from '../core/ClientAction'
import { ClientState } from '../core/FullClient'
import { CallLink, CallRecord } from '../core/Calls'
import { LinkedDevice, NotificationRule, WalletEntry } from '../core/Settings'
import { ChatThread } from '../core/Chats'
import { LinkedDeviceProvisionUri, parseLinkedDeviceUri } from '../core/SignalAuthPinAndVerify'

@Component
export struct ServicePane {
  @Prop state: ClientState = new ClientState()
  @Prop page: string = ''
  @Prop target: string = ''
  @Prop focusId: string = ''
  @Prop busy: boolean = false
  send: (a: Action) => Promise<boolean> = async () => false
  go: (page: string, target: string, focusId: string) => void = () => {}
  @State private section: string = ''
  @State private text: string = ''
  @State private second: string = ''
  @State private peer: string = ''
  @State private selected: string = ''
  @State private confirm: string = ''
  @State private notice: string = ''
  private qrGeneration: number = 0

  aboutToAppear(): void {
    if (this.page === 'settings' && this.focusId === 'notifications') {
      this.section = 'notifications'
      this.selected = this.target
    }
  }

  aboutToDisappear(): void { this.qrGeneration++ }

  private async scanDeviceQr(): Promise<void> {
    if (this.busy) return
    const generation = ++this.qrGeneration
    const owner = this.state.owner
    try {
      const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext
      const value = await pickQrText(ctx)
      if (generation !== this.qrGeneration || owner !== this.state.owner || !value) return
      if (!parseLinkedDeviceUri(value)) throw new Error('Invalid pairing QR')
      this.text = value
      this.notice = 'Pairing code scanned. Confirm linking to continue.'
    } catch (error) {
      if (generation === this.qrGeneration) this.notice = 'Could not read a valid pairing QR image.'
    }
  }

  private async act(a: Action): Promise<void> {
    if (this.busy) return
    const ok = await this.send(a)
    if (ok && a.kind === 'call.link.join') this.go('call', '', '')
    this.notice = ok ? 'Saved' : 'Action was not completed'
  }

  private async pin(): Promise<void> {
    if (this.busy || !this.second || this.second.length < 4) {
      this.notice = 'Enter a new PIN of at least four digits'
      return
    }
    const oldPin = this.text
    const newPin = this.second
    this.text = ''
    this.second = ''
    const ok = await this.send(new Action('settings.pin.change', '', '', oldPin, newPin))
    this.notice = ok ? 'PIN changed' : 'PIN change failed'
  }

  private linkDevice(): void {
    let parsed: LinkedDeviceProvisionUri | null = null
    try { parsed = parseLinkedDeviceUri(this.text) }
    catch (error) { this.notice = 'Invalid pairing code'; return }
    if (!parsed) { this.notice = 'Enter a valid pairing code'; return }
    this.act(new Action('settings.device.link', '', parsed.uuid, this.second || 'Linked device', parsed.publicKey))
    this.text = ''
    this.second = ''
  }

  private selectedLink(): CallLink | null {
    const found = this.state.calls.links.find((link: CallLink) => link.id === this.selected)
    return found ? found : null
  }

  private liveLabel(): string {
    const live = this.state.calls.live
    return live.phase ? live.peer + ' · ' + live.phase : 'No call prepared'
  }

  private asDate(value: number): string {
    return value > 0 ? new Date(value).toLocaleString() : 'Never'
  }

  @Builder
  private toggle(label: string, kind: string, value: boolean) {
    Row({ space: 8 }) {
      Text(label).layoutWeight(1)
      Button(value ? 'On' : 'Off').enabled(!this.busy)
        .onClick(() => this.act(new Action(kind, kind.startsWith('call.') ? this.state.calls.live.id : '',
          '', '', '', value ? 0 : 1)))
    }.width('100%').padding(6)
  }

  @Builder
  private callsPage() {
    Column({ space: 10 }) {
      Row({ space: 8 }) {
        Button('All').onClick(() => this.act(new Action('call.filter', '', '', 'all')))
        Button('Missed').onClick(() => this.act(new Action('call.filter', '', '', 'missed')))
        Text('Showing ' + this.state.calls.filter)
      }
      ForEach(this.state.calls.history.filter((record: CallRecord) =>
        this.state.calls.filter !== 'missed' || record.result === 'missed'), (record: CallRecord) => {
        Row({ space: 8 }) {
          Button(record.peer + ' · ' + record.result).layoutWeight(1)
            .onClick(() => this.go('call', record.id, 'history'))
          Button('Delete').enabled(!this.busy).onClick(() => { this.confirm = record.id })
        }.width('100%')
        if (this.confirm === record.id) {
          Row({ space: 8 }) {
            Text('Delete this record?')
            Button('Confirm').onClick(() => {
              this.act(new Action('call.history.delete', '', record.id, '', 'confirm'))
              this.confirm = ''
            })
            Button('Cancel').onClick(() => { this.confirm = '' })
          }
        }
      }, (record: CallRecord) => record.id)
      if (!this.state.remote) {
        Text('Controlled local missed-call input').fontColor('#606B7A')
        TextInput({ placeholder: 'Known contact ID', text: this.peer }).onChange((value: string) => { this.peer = value })
        Button('Add missed call').enabled(!this.busy && this.peer.length > 0)
          .onClick(() => this.act(new Action('call.history.missed', this.peer, 'missed-' + Date.now().toString())))
      }
      Button(this.state.calls.live.permission ? 'Return to call' : 'New call or lobby')
        .onClick(() => this.go('call', '', ''))
      Text('Call links').fontSize(19).fontWeight(FontWeight.Bold)
      TextInput({ placeholder: 'Meeting name', text: this.text }).onChange((value: string) => { this.text = value })
      Button('Create approval link').enabled(!this.busy)
        .onClick(() => this.act(new Action('call.link.create', '', 'link-' + Date.now().toString(), this.text, '', 1)))
      ForEach(this.state.calls.links, (link: CallLink) => {
        Button(link.title + (link.revoked ? ' · revoked' : ' · approval required'))
          .onClick(() => { this.selected = link.id; this.go('call', link.id, 'link') })
      }, (link: CallLink) => link.id + ':' + this.state.rev.toString())
      if (this.state.remote) {
        Text('Call link creation needs a live call service.').fontColor('#606B7A')
      }
    }.width('100%').alignItems(HorizontalAlign.Start)
  }

  @Builder
  private callPage() {
    Column({ space: 10 }) {
      if (this.focusId === 'history') {
        ForEach(this.state.calls.history.filter((record: CallRecord) => record.id === this.target), (record: CallRecord) => {
          Text('Participant: ' + record.peer)
          Text('Started: ' + this.asDate(record.started))
          Text('Ended: ' + this.asDate(record.ended))
          Text('Result: ' + record.result)
        }, (record: CallRecord) => record.id)
      } else if (this.focusId === 'link') {
        ForEach(this.state.calls.links.filter((link: CallLink) => link.id === this.target), (link: CallLink) => {
          Text(link.title).fontSize(20).fontWeight(FontWeight.Bold)
          Text(link.url).fontColor('#596577')
          Text(link.revoked ? 'Revoked' : 'Approval required: ' + (link.approval ? 'yes' : 'no'))
          TextInput({ placeholder: 'New meeting name', text: this.text }).onChange((v: string) => { this.text = v })
          Button('Rename').enabled(!this.busy && !link.revoked).onClick(() => this.act(new Action('call.link.rename', link.id, '', this.text)))
          TextInput({ placeholder: 'Share with thread ID', text: this.peer }).onChange((v: string) => { this.peer = v })
          Button('Share to chat').enabled(!this.busy && !link.revoked)
            .onClick(() => this.act(new Action('call.link.share', this.peer, link.id, '', 'share-' + Date.now().toString())))
          TextInput({ placeholder: 'Controlled requesting peer ID', text: this.second }).onChange((v: string) => { this.second = v })
          Button('Simulate join request').enabled(!this.busy && !this.state.remote && !link.revoked)
            .onClick(() => this.act(new Action('call.link.request', link.id, this.second)))
          ForEach(link.requests, (id: string) => {
            Row({ space: 8 }) {
              Text(id).layoutWeight(1)
              Button('Approve').onClick(() => this.act(new Action('call.link.approve', link.id, id)))
              Button('Deny').onClick(() => this.act(new Action('call.link.deny', link.id, id)))
            }
          }, (id: string) => id)
          Button('Join as approved peer · controlled local mode').enabled(!this.state.remote && !link.revoked)
            .onClick(() => this.act(new Action('call.link.join', link.id, 'call-' + Date.now().toString(), '', this.second)))
          Button('Revoke link').enabled(!this.busy && !link.revoked).onClick(() => { this.confirm = link.id })
          if (this.confirm === link.id) {
            Button('Confirm revocation').onClick(() => { this.act(new Action('call.link.revoke', link.id, '', '', 'confirm')); this.confirm = '' })
          }
        }, (link: CallLink) => link.id + ':' + this.state.rev.toString())
      } else {
        Text(this.liveLabel()).fontSize(20)
        if (this.state.calls.live.phase === '' || this.state.calls.live.phase === 'ended') {
          if (this.target) {
            Button('Prepare call with ' + this.target).enabled(!this.busy)
              .onClick(() => this.act(new Action('call.prepare', this.target, 'call-' + Date.now().toString())))
          }
          TextInput({ placeholder: 'Contact or group ID', text: this.peer }).onChange((v: string) => { this.peer = v })
          Button('Prepare call').enabled(!this.busy && this.peer.length > 0)
            .onClick(() => this.act(new Action('call.prepare', this.peer, 'call-' + Date.now().toString())))
        } else {
          this.toggle('Microphone', 'call.microphone', this.state.calls.live.microphone)
          this.toggle('Video', 'call.video', this.state.calls.live.video)
          this.toggle('Front camera', 'call.camera', this.state.calls.live.front)
          this.toggle('Speaker', 'call.speaker', this.state.calls.live.speaker)
          if (this.state.calls.live.phase === 'ready') {
            Button('Connect · requires permission and call service').enabled(!this.busy)
              .onClick(() => this.act(new Action('call.connect', this.state.calls.live.id)))
          }
          if (this.state.calls.live.phase === 'connecting' && !this.state.remote) {
            Button('Simulate connected · controlled local mode').onClick(() => this.act(new Action('call.connected', this.state.calls.live.id)))
          }
          Button('End call').onClick(() => this.act(new Action('call.end', this.state.calls.live.id)))
        }
        if (this.state.remote) {
          Text('Native call media and signaling require a live service.').fontColor('#606B7A')
        }
      }
    }.width('100%').alignItems(HorizontalAlign.Start)
  }

  @Builder
  private settingsHome() {
    Column({ space: 8 }) {
      Button('Account and verification').onClick(() => this.go('identity', '', ''))
      Button('Linked devices').onClick(() => { this.section = 'devices' })
      Button('Chats and media').onClick(() => { this.section = 'media' })
      Button('Appearance and wallpaper').onClick(() => this.go('appearance', '', ''))
      Button('Notifications').onClick(() => { this.section = 'notifications' })
      Button('Privacy and PIN').onClick(() => { this.section = 'privacy' })
      Button('Proxy').onClick(() => { this.section = 'proxy' })
      Button('Storage').onClick(() => { this.section = 'storage' })
      Button('Backups').onClick(() => { this.section = 'backups' })
      Button('Payments').onClick(() => { this.section = 'wallet' })
      Button('Help').onClick(() => { this.section = 'help' })
      Button('Profile').onClick(() => this.go('profile', '', ''))
    }.width('100%').alignItems(HorizontalAlign.Start)
  }

  @Builder
  private settingsSection() {
    Column({ space: 10 }) {
      Button('‹ Settings').onClick(() => { this.section = ''; this.text = ''; this.second = ''; this.notice = '' })
      Text(this.section).fontSize(20).fontWeight(FontWeight.Bold)
      if (this.section === 'devices') {
        Text('Pairing code · controlled local mode').fontColor('#606B7A')
        Button('Scan pairing QR image').enabled(!this.busy).onClick(() => this.scanDeviceQr())
        TextInput({ placeholder: 'sgnl://linkdevice?...', text: this.text }).onChange((v: string) => { this.text = v })
        TextInput({ placeholder: 'Device name', text: this.second }).onChange((v: string) => { this.second = v })
        Button('Link device').enabled(!this.busy).onClick(() => this.linkDevice())
        ForEach(this.state.settings.devices, (device: LinkedDevice) => {
          Text(device.name + ' · ' + this.asDate(device.linkedAt))
          Button('Select ' + device.name).onClick(() => { this.selected = device.id; this.text = device.name })
        }, (device: LinkedDevice) => device.id + ':' + this.state.rev.toString())
        if (this.selected) {
          TextInput({ placeholder: 'Rename selected device', text: this.text }).onChange((v: string) => { this.text = v })
          Button('Rename').onClick(() => this.act(new Action('settings.device.rename', '', this.selected, this.text)))
          Button('Unlink').onClick(() => { this.confirm = this.selected })
          if (this.confirm === this.selected) {
            Button('Confirm unlink').onClick(() => {
              this.act(new Action('settings.device.unlink', '', this.selected, '', 'confirm')); this.confirm = ''
            })
          }
        }
      } else if (this.section === 'media') {
        this.toggle('Mobile auto download', 'settings.download', this.state.settings.download)
        Button('Contacts').onClick(() => this.go('contacts', '', ''))
      } else if (this.section === 'notifications') {
        Text('Choose a chat to set its sound and mute period.')
        ForEach(this.state.chats.threads, (thread: ChatThread) => {
          Button(thread.title).onClick(() => { this.selected = thread.id })
        }, (thread: ChatThread) => thread.id + ':' + this.state.rev.toString())
        if (this.selected) {
          Text('Selected: ' + this.selected)
          ForEach(this.state.settings.notifications.filter((rule: NotificationRule) => rule.thread === this.selected), (rule: NotificationRule) => {
            Text('Sound: ' + rule.sound + ' · muted until ' + this.asDate(rule.muteUntil))
          }, (rule: NotificationRule) => rule.thread + ':' + this.state.rev.toString())
          Button('Enable system notifications').onClick(async () => {
            try { await notificationManager.requestEnableNotification(this.getUIContext().getHostContext() as common.UIAbilityContext) }
            catch { this.notice = 'Notification access unavailable' }
          })
          Row({ space: 6 }) {
            Button('Default sound').onClick(() => this.act(new Action('settings.notification.sound', this.selected, '', 'Default')))
            Button('Silent').onClick(() => this.act(new Action('settings.notification.sound', this.selected, '', 'Silent')))
          }
          Button('Mute for 1 hour').onClick(() => this.act(new Action('settings.notification.mute', this.selected, '', '', '', Date.now() + 3600000)))
          Button('Unmute').onClick(() => this.act(new Action('settings.notification.mute', this.selected)))
        }
      } else if (this.section === 'privacy') {
        this.toggle('App lock', 'settings.lock', this.state.settings.lock)
        this.toggle('Screen protection', 'settings.screen', this.state.settings.screen)
        this.toggle('Read receipts', 'settings.receipts', this.state.settings.receipts)
        this.toggle('Typing indicators', 'settings.typing', this.state.settings.typing)
        this.toggle('Sealed sender', 'settings.sealed', this.state.settings.sealed)
        this.toggle('Phone number visible', 'settings.number', this.state.settings.numberVisible)
        Text(this.state.settings.pinEnabled ? 'PIN enabled' : 'No PIN set')
        TextInput({ placeholder: 'Current PIN (blank for first setup)', text: this.text }).type(InputType.Password)
          .onChange((v: string) => { this.text = v })
        TextInput({ placeholder: 'New numeric PIN', text: this.second }).type(InputType.Password)
          .onChange((v: string) => { this.second = v })
        Button('Change PIN').enabled(!this.busy).onClick(() => this.pin())
      } else if (this.section === 'proxy') {
        Text('Current proxy: ' + (this.state.settings.proxy || 'Off'))
        TextInput({ placeholder: 'host:port', text: this.text }).onChange((v: string) => { this.text = v })
        Button('Save proxy').enabled(!this.busy).onClick(() => this.act(new Action('settings.proxy', '', '', this.text)))
        Button('Disable proxy').enabled(!this.busy).onClick(() => this.act(new Action('settings.proxy.disable')))
      } else if (this.section === 'storage') {
        ForEach(this.state.chats.threads, (thread: ChatThread) => {
          Text(thread.title + ' · ' + chatStorage(this.state, thread.id))
          Button('Clear media').onClick(() => { this.confirm = thread.id })
          if (this.confirm === thread.id) {
            Button('Confirm clear for ' + thread.title).onClick(() => {
              this.act(new Action('settings.media.clear', thread.id, '', '', 'confirm')); this.confirm = ''
            })
          }
        }, (thread: ChatThread) => thread.id + ':' + this.state.rev.toString())
      } else if (this.section === 'backups') {
        Text('Last completed: ' + this.asDate(this.state.settings.backupAt))
        this.toggle('Cloud destination', 'settings.backup.cloud', this.state.settings.cloud)
        Text('Next scheduled: ' + this.asDate(this.state.settings.backupDue))
        Button('Schedule daily backup starting tomorrow').onClick(() => this.act(new Action('settings.schedule', '', '', '', '', Date.now() + 86400000)))
        Button('Stop schedule').onClick(() => this.act(new Action('settings.schedule')))
        Button('Back up now').enabled(!this.busy).onClick(() => this.act(new Action('backup.save')))
        Button('Restore current account backup').enabled(!this.busy).onClick(() => { this.confirm = 'restore' })
        if (this.confirm === 'restore') {
          Button('Confirm restore').onClick(() => {
            this.act(new Action('backup.restore')); this.confirm = ''
          })
        }
      } else if (this.section === 'wallet') {
        this.toggle('Wallet', 'settings.wallet', this.state.settings.wallet)
        Text('Current account only · ' + this.state.owner)
        Text('Balance: ' + this.state.settings.ledger.reduce((sum: number, entry: WalletEntry) => sum + entry.amount, 0))
        ForEach(this.state.settings.ledger, (entry: WalletEntry) => {
          Text(entry.label + ' · ' + entry.amount + ' · ' + this.asDate(entry.at))
        }, (entry: WalletEntry) => entry.id)
        if (!this.state.remote && this.state.settings.wallet) {
          Text('Controlled local transaction input').fontColor('#606B7A')
          TextInput({ placeholder: 'Description', text: this.text }).onChange((v: string) => { this.text = v })
          TextInput({ placeholder: 'Signed amount in minor units', text: this.second }).onChange((v: string) => { this.second = v })
          Button('Record transaction').enabled(!this.busy && this.text.length > 0 && this.second.length > 0)
            .onClick(() => this.act(new Action('settings.wallet.entry', '', 'entry-' + Date.now().toString(),
              this.text, '', Number(this.second))))
        }
        if (this.state.remote) {
          Text('Payments service unavailable.').fontColor('#606B7A')
        }
      } else if (this.section === 'help') {
        Text('Debug preview: App diagnostics: account active; content excluded; credentials excluded.')
        Text('Last submission: ' + this.asDate(this.state.settings.helpSubmittedAt))
        Button(this.state.remote ? 'Submit redacted report' : 'Record controlled local submission')
          .enabled(!this.busy).onClick(() => this.act(new Action('settings.help.submitted', '', '',
            'App diagnostics: account active; content excluded; credentials excluded.', '', 1)))
      }
    }.width('100%').alignItems(HorizontalAlign.Start)
  }

  build() {
    Scroll() {
      Column({ space: 12 }) {
        if (this.page === 'calls') this.callsPage()
        else if (this.page === 'call') this.callPage()
        else if (this.page === 'settings') {
          if (this.section === '') this.settingsHome()
          else this.settingsSection()
        }
        if (this.notice) {
          Text(this.notice).fontColor('#596577')
        }
      }.width('100%').padding(16).alignItems(HorizontalAlign.Start)
    }.width('100%').height('100%')
  }
}
