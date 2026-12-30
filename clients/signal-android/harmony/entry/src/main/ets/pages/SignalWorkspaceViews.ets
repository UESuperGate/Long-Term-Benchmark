import { common } from '@kit.AbilityKit'
import { VoiceHistory, voiceScope, VOICE_GATEWAY_ORIGIN } from '../platform/VoiceHistory'
import { VoiceMessage } from '../core/VoiceOutbox'
import { MediaPanel } from '../components/MediaPanel'
import { VoicePanel } from '../components/VoicePanel'
import { MediaStudio } from '../components/MediaStudio'
import { IdentityPanel } from '../components/IdentityPanel'
import { AccountAuthority } from '../core/IdentityFlow'

@Component
export struct SignalChatView {
  @Prop contactName: string = 'Note to Self'
  onBack: () => void = () => {}
  @State private tool: string = ''
  @State private draft: string = ''
  @State private attachment: string = ''

  @State private messages: VoiceMessage[] = []
  @State private historyError: string = ''
  @State private replay: string = ''

  aboutToAppear(): void {
    this.refreshVoice()
  }

  private async refreshVoice(): Promise<void> {
    const name = this.contactName
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext
      const scope = await voiceScope(name)
      if (name !== this.contactName) return
      this.messages = new VoiceHistory(context.filesDir, scope).read()
      this.historyError = ''
    } catch {
      this.historyError = 'Voice history unavailable'
    }
  }

  build() {
    if (this.tool === 'keyboard') {
      MediaPanel({
        onPick: (emoji: string, uri: string) => {
          if (uri) this.attachment = uri
          this.draft += emoji
          this.tool = ''
        },
        onBack: () => { this.tool = '' }
      })
    } else if (this.tool === 'voice') {
      VoicePanel({ conversation: this.contactName, replayId: this.replay, onBack: () => {
        this.tool = ''
        this.refreshVoice()
      } })
    } else if (this.tool === 'studio') {
      MediaStudio({ conversation: this.contactName, onBack: () => { this.tool = '' } })
    } else {
      Column({ space: 16 }) {
        Row({ space: 12 }) {
          Button('Back').id('sig-chat-back').onClick(() => this.onBack())
          Text(this.contactName).fontSize(21).fontWeight(FontWeight.Medium)
        }.justifyContent(FlexAlign.Start).width('100%')
        Text(VOICE_GATEWAY_ORIGIN ? 'Voice gateway enabled.' : 'Voice notes are delivered within this local workspace.')
          .fontColor('#545863').fontSize(14)
        Scroll() {
          Column({ space: 14 }) {
            Button('Conversation media and editor').id('sig09-viewer-open').width('100%')
              .onClick(() => { this.tool = 'studio' })
            Button('Record or review voice note').id('sig07-waveform-btn').width('100%')
              .onClick(() => { this.replay = ''; this.tool = 'voice' })
            if (this.historyError) {
              Text(this.historyError)
            }
            ForEach(this.messages, (message: VoiceMessage) => {
              Column({ space: 6 }) {
                Text((message.envelope.durationMs / 1000).toFixed(1) + ' s · ' + message.status +
                  (message.status === 'sent' ? ' · Play' : ' · Retry'))
                Row({ space: 2 }) {
                  ForEach(message.envelope.waveform, (peak: number) => {
                    Row().height(3 + peak * 0.32).width(3).borderRadius(2).backgroundColor('#2754AD')
                  }, (peak: number, index: number) => index.toString())
                }.height(36)
              }.padding(10).borderRadius(16).backgroundColor('#E5ECFF').onClick(() => {
                this.replay = message.envelope.clientId
                this.tool = 'voice'
              })
            }, (message: VoiceMessage) => message.envelope.clientId + message.status)
            if (this.attachment) {
              Image(this.attachment).width('100%').height(168).objectFit(ImageFit.Contain)
              Button('Remove attachment').onClick(() => { this.attachment = '' })
            }
          }.width('100%').alignItems(HorizontalAlign.Center)
        }.width('100%').layoutWeight(1)
        TextArea({ placeholder: 'Message draft', text: this.draft }).maxLines(4)
          .onChange(value => { this.draft = value })
        Button('Emoji, stickers and GIFs').id('sig01-keyboard-btn').width('100%')
          .onClick(() => { this.tool = 'keyboard' })
      }.width('100%').height('100%').alignItems(HorizontalAlign.Start).padding(16).backgroundColor('#FBFCFF')
    }
  }
}

@Component
export struct SignalSettingsView {
  authority: AccountAuthority | null = null
  @Prop probeSummary: string = ''
  @Prop probeOk: boolean = false
  @Prop probeBusy: boolean = false
  onRunProbe: () => void = () => {}
  onBack: () => void = () => {}
  @State private tool: string = ''

  build() {
    if (this.tool === 'packs') {
      MediaPanel({ manageOnly: true, onBack: () => { this.tool = '' } })
    } else if (this.tool) {
      IdentityPanel({ mode: this.tool, authority: this.authority,
        onBack: () => { this.tool = '' }, onLocal: () => this.onBack() })
    } else {
      Scroll() {
        Column({ space: 18 }) {
          Row({ space: 12 }) {
            Button('Back').id('sig-settings-back').onClick(() => this.onBack())
            Text('Settings').fontSize(22).fontWeight(FontWeight.Medium)
          }.width('100%').justifyContent(FlexAlign.Start)
          Button('Sticker packs').id('sig02-stickers-btn').width('100%').onClick(() => { this.tool = 'packs' })
          Button('Passkeys and two-step verification').id('sig08-passkey-btn').width('100%')
            .onClick(() => { this.tool = 'security' })
          Button('Find by username').width('100%').onClick(() => { this.tool = 'contacts' })
          Divider()
          Text('Native libsignal diagnostics').fontSize(17)
          Text(this.probeSummary).id('signal-probe-summary').fontSize(14)
            .fontColor(this.probeOk ? '#1B7F4A' : '#8A1F11')
          Button(this.probeBusy ? 'Probing…' : 'Re-run libsignal probe').id('signal-probe-run')
            .enabled(!this.probeBusy).onClick(() => this.onRunProbe())
        }.padding(16).width('100%').alignItems(HorizontalAlign.Start)
      }.width('100%').height('100%').backgroundColor('#FBFCFF')
    }
  }
}
