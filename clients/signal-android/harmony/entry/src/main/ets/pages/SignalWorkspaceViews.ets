import {
  SignalBenchActionResult,
  runMediaEditorBenchAction,
  runMediaKeyboardBenchAction,
  runNumberlessRegistrationBenchAction,
  runPagedMediaViewerBenchAction,
  runPasskey2faBenchAction,
  runStickerManagementBenchAction,
  runVoiceWaveformBenchAction,
} from '../core/SignalBenchServices';

@Component
export struct SignalChatView {
  @Prop contactName: string = 'Note to Self';
  onBack: () => void = (): void => {};

  @State waveformSummary: string = 'Tap to decode voice waveform';
  @State waveformDecoded: boolean = false;
  @State viewerSummary: string = '';
  @State viewerOpen: boolean = false;
  @State keyboardOpen: boolean = false;
  @State keyboardSummary: string = '';
  @State editorSummary: string = '';
  @State videoMuted: boolean = false;

  build() {
    Column() {
      // Signal Chat Top Bar
      Row({ space: 10 }) {
        Text('←')
          .id('sig-chat-back')
          .fontSize(22)
          .fontColor('#FFFFFF')
          .width(34)
          .height(34)
          .textAlign(TextAlign.Center)
          .onClick(() => this.onBack())

        Text(this.contactName.slice(0, 2).toUpperCase())
          .width(36)
          .height(36)
          .borderRadius(18)
          .backgroundColor('#2558C4')
          .fontColor('#FFFFFF')
          .fontSize(13)
          .fontWeight(FontWeight.Bold)
          .textAlign(TextAlign.Center)

        Column({ space: 1 }) {
          Text(this.contactName)
            .fontSize(17)
            .fontWeight(FontWeight.Medium)
            .fontColor('#FFFFFF')
          Text('Sealed Sender · Disappearing 4w')
            .fontSize(11)
            .fontColor('#DCE7FF')
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')
      .height(56)
      .padding({ left: 8, right: 12 })
      .backgroundColor('#3A76F0')

      Scroll() {
        Column({ space: 12 }) {
          // Incoming Voice Message with Waveform (sig07)
          Column({ space: 6 }) {
            Text('Alice')
              .fontSize(12)
              .fontWeight(FontWeight.Medium)
              .fontColor('#3A76F0')
            Row({ space: 8 }) {
              Text('▶ 0:18')
                .fontSize(12)
                .fontColor('#FFFFFF')
                .backgroundColor('#3A76F0')
                .padding({ left: 8, right: 8, top: 4, bottom: 4 })
                .borderRadius(12)
              Text(this.waveformDecoded ? '▁▃▆█▅▇▃▁ · Decoded' : '▁▂▄▂▅▃▂▁ · Decode Waveform')
                .id('sig07-waveform-btn')
                .fontSize(12)
                .fontColor('#1A1A1A')
                .onClick(() => {
                  const res: SignalBenchActionResult = runVoiceWaveformBenchAction();
                  this.waveformDecoded = res.enabled;
                  this.waveformSummary = res.summary;
                })
            }
            if (this.waveformDecoded) {
              Text(this.waveformSummary)
                .id('sig07-waveform-status')
                .fontSize(11)
                .fontColor('#1B7F4A')
            }
          }
          .padding(12)
          .backgroundColor('#FFFFFF')
          .borderRadius(12)
          .alignItems(HorizontalAlign.Start)
          .alignSelf(ItemAlign.Start)

          // Outgoing Media Attachment -> Paged Media Viewer (sig09)
          Column({ space: 6 }) {
            Text('sunset_clip.mp4 · 1080p')
              .fontSize(14)
              .fontWeight(FontWeight.Medium)
              .fontColor('#FFFFFF')
            Row({ space: 8 }) {
              Button(this.viewerOpen ? 'Viewer Open' : 'Open Media Viewer')
                .id('sig09-viewer-open')
                .height(30)
                .fontSize(12)
                .fontColor('#3A76F0')
                .backgroundColor('#FFFFFF')
                .onClick(() => {
                  const res: SignalBenchActionResult = runPagedMediaViewerBenchAction();
                  this.viewerOpen = true;
                  this.viewerSummary = res.summary;
                })
              Button(this.videoMuted ? 'Muted ✓' : 'Mute Audio')
                .id('sig03-editor-btn')
                .height(30)
                .fontSize(12)
                .fontColor('#FFFFFF')
                .backgroundColor('#2558C4')
                .onClick(() => {
                  const res: SignalBenchActionResult = runMediaEditorBenchAction();
                  this.videoMuted = true;
                  this.editorSummary = res.summary;
                })
            }
            if (this.viewerSummary.length > 0) {
              Text(this.viewerSummary)
                .id('sig09-viewer-status')
                .fontSize(11)
                .fontColor('#EBF2FF')
            }
            if (this.editorSummary.length > 0) {
              Text(this.editorSummary)
                .id('sig03-editor-status')
                .fontSize(11)
                .fontColor('#EBF2FF')
            }
          }
          .padding(12)
          .backgroundColor('#3A76F0')
          .borderRadius(12)
          .alignItems(HorizontalAlign.Start)
          .alignSelf(ItemAlign.End)
        }
        .width('100%')
        .padding(14)
      }
      .width('100%')
      .layoutWeight(1)
      .backgroundColor('#ECEFF4')

      // Media Keyboard Drawer (sig01)
      if (this.keyboardOpen) {
        Column({ space: 6 }) {
          Text('Media Keyboard · EMOJI | STICKER | GIF')
            .fontSize(12)
            .fontWeight(FontWeight.Medium)
            .fontColor('#3A76F0')
          Text(this.keyboardSummary)
            .id('sig01-keyboard-status')
            .fontSize(12)
            .fontColor('#1A1A1A')
        }
        .width('100%')
        .padding(12)
        .backgroundColor('#FFFFFF')
        .alignItems(HorizontalAlign.Start)
      }

      // Bottom Composer
      Row({ space: 8 }) {
        Button('Stickers / GIF')
          .id('sig01-keyboard-btn')
          .height(36)
          .fontSize(12)
          .fontColor('#3A76F0')
          .backgroundColor('#E8EFFD')
          .onClick(() => {
            const res: SignalBenchActionResult = runMediaKeyboardBenchAction();
            this.keyboardOpen = true;
            this.keyboardSummary = res.summary;
          })

        Text('Signal message')
          .fontSize(14)
          .fontColor('#8E959E')
          .backgroundColor('#F4F6F8')
          .padding({ left: 14, right: 14, top: 9, bottom: 9 })
          .borderRadius(18)
          .layoutWeight(1)
      }
      .width('100%')
      .padding({ left: 10, right: 10, top: 8, bottom: 8 })
      .backgroundColor('#FFFFFF')
    }
    .width('100%')
    .height('100%')
  }
}

@Component
export struct SignalSettingsView {
  @Prop probeSummary: string = '';
  @Prop probeOk: boolean = false;
  @Prop probeBusy: boolean = false;
  onRunProbe: () => void = (): void => {};
  onBack: () => void = (): void => {};

  @State stickersSummary: string = 'Manage installed & available sticker packs';
  @State passkeySummary: string = 'Protect your account with Passkey 2FA';

  build() {
    Column() {
      Row({ space: 12 }) {
        Text('←')
          .id('sig-settings-back')
          .fontSize(22)
          .fontColor('#FFFFFF')
          .width(34)
          .height(34)
          .textAlign(TextAlign.Center)
          .onClick(() => this.onBack())
        Text('Settings')
          .fontSize(20)
          .fontWeight(FontWeight.Medium)
          .fontColor('#FFFFFF')
          .layoutWeight(1)
      }
      .width('100%')
      .height(56)
      .padding({ left: 10, right: 14 })
      .backgroundColor('#3A76F0')

      Scroll() {
        Column({ space: 10 }) {
          Column({ space: 4 }) {
            Text('Chats & Stickers')
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor('#3A76F0')
            Row() {
              Column({ space: 2 }) {
                Text('Sticker Packs').fontSize(15).fontColor('#1A1A1A')
                Text(this.stickersSummary).id('sig02-stickers-status').fontSize(12).fontColor('#555555')
              }.layoutWeight(1).alignItems(HorizontalAlign.Start)
              Text('Manage ›').fontSize(13).fontColor('#3A76F0')
            }
            .id('sig02-stickers-btn')
            .width('100%')
            .padding(14)
            .backgroundColor('#FFFFFF')
            .borderRadius(8)
            .onClick(() => {
              const res: SignalBenchActionResult = runStickerManagementBenchAction();
              this.stickersSummary = res.summary;
            })
          }.width('100%').alignItems(HorizontalAlign.Start)

          Column({ space: 4 }) {
            Text('Account & Security')
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor('#3A76F0')
            Row() {
              Column({ space: 2 }) {
                Text('Passkey 2FA').fontSize(15).fontColor('#1A1A1A')
                Text(this.passkeySummary).id('sig08-passkey-status').fontSize(12).fontColor('#555555')
              }.layoutWeight(1).alignItems(HorizontalAlign.Start)
              Text('Configure ›').fontSize(13).fontColor('#3A76F0')
            }
            .id('sig08-passkey-btn')
            .width('100%')
            .padding(14)
            .backgroundColor('#FFFFFF')
            .borderRadius(8)
            .onClick(() => {
              const res: SignalBenchActionResult = runPasskey2faBenchAction();
              this.passkeySummary = res.summary;
            })
          }.width('100%').alignItems(HorizontalAlign.Start)

          Column({ space: 6 }) {
            Text('Native libsignal Diagnostics')
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor('#3A76F0')
            Text(this.probeSummary)
              .id('signal-probe-summary')
              .fontSize(13)
              .fontColor(this.probeOk ? '#1B7F4A' : '#8A1F11')
            Button(this.probeBusy ? 'Probing…' : 'Re-run libsignal probe')
              .id('signal-probe-run')
              .height(34)
              .enabled(!this.probeBusy)
              .onClick(() => this.onRunProbe())
          }
          .width('100%')
          .padding(14)
          .backgroundColor('#FFFFFF')
          .borderRadius(8)
          .alignItems(HorizontalAlign.Start)
        }
        .width('100%')
        .padding(14)
      }
      .width('100%')
      .layoutWeight(1)
      .backgroundColor('#F0F2F5')
    }
    .width('100%')
    .height('100%')
  }
}

@Component
export struct SignalNumberlessRegView {
  onBack: () => void = (): void => {};
  @State regSummary: string = 'Register using a username without sharing a phone number';

  build() {
    Column() {
      Row({ space: 12 }) {
        Text('←')
          .id('sig-reg-back')
          .fontSize(22)
          .fontColor('#FFFFFF')
          .width(34)
          .height(34)
          .textAlign(TextAlign.Center)
          .onClick(() => this.onBack())
        Text('Username Onboarding')
          .fontSize(20)
          .fontWeight(FontWeight.Medium)
          .fontColor('#FFFFFF')
          .layoutWeight(1)
      }
      .width('100%')
      .height(56)
      .padding({ left: 10, right: 14 })
      .backgroundColor('#3A76F0')

      Column({ space: 12 }) {
        Text('Numberless Registration')
          .fontSize(20)
          .fontWeight(FontWeight.Bold)
          .fontColor('#1A1A1A')
        Text(this.regSummary)
          .id('sig06-reg-status')
          .fontSize(13)
          .fontColor('#444444')
        Button('Complete Numberless Registration')
          .id('sig06-reg-btn')
          .width('100%')
          .height(40)
          .fontColor('#FFFFFF')
          .backgroundColor('#3A76F0')
          .onClick(() => {
            const res: SignalBenchActionResult = runNumberlessRegistrationBenchAction();
            this.regSummary = res.summary;
          })
      }
      .width('100%')
      .padding(16)
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#FFFFFF')
  }
}
