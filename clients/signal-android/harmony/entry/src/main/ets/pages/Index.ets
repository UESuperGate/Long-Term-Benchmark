import { SignalProbe, SignalProbeStatus } from '../platform/SignalProbe';
import { LocalIdentity, PublicSignedPreKey } from '../platform/LocalIdentity';
import { common } from '@kit.AbilityKit';
import crypto from '@ohos.security.cryptoFramework';
import util from '@ohos.util';
import { CONTROLLED_REGISTRATION_ORIGIN } from '../platform/RegistrationProfile';
import { ControlledRegistration } from './ControlledRegistration';
import { Conversations } from './Conversations';
import { defaultWindowSecurityPolicy } from '../core/SignalAppAndCore';
import { SignalKeyValueStore } from '../core/SignalStorageAndDatabase';
import { NotificationDisplayPrivacy, defaultSignalBadges, formatNotificationPreview } from '../core/SignalNotificationsAndPayments';
import { ConversationThreadRecord, filterConversations } from '../core/SignalConversationsAndMessaging';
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

async function kyberFingerprint(key: PublicSignedPreKey | null): Promise<string> {
  if (!key) return '';
  const base64 = new util.Base64Helper();
  const publicKey = base64.decodeSync(key.publicKey);
  const signature = base64.decodeSync(key.signature);
  if (publicKey.length !== 1569 || publicKey[0] !== 8 || signature.length !== 64) {
    throw new Error('Invalid Kyber1024 public pre-key');
  }
  const hash = crypto.createMd('SHA256');
  await hash.update({ data: new util.TextEncoder().encodeInto(key.id + ':' + key.publicKey + ':' + key.signature) });
  return base64.encodeToStringSync((await hash.digest()).data);
}

@Entry
@Component
struct Index {
  @State probeBusy: boolean = false;
  @State probeOk: boolean = false;
  @State probeSummary: string = 'Native probe not run yet';
  @State probeDetail: string = '';
  private probe: SignalProbe = new SignalProbe();
  private aciIdentity: LocalIdentity = new LocalIdentity('aci');
  private pniIdentity: LocalIdentity = new LocalIdentity('pni');
  @State identityKey: string = '';
  @State phoneIdentityKey: string = '';
  @State aciPreKey: PublicSignedPreKey | null = null;
  @State pniPreKey: PublicSignedPreKey | null = null;
  @State aciKyberFingerprint: string = '';
  @State pniKyberFingerprint: string = '';
  @State identityError: string = '';
  @State identityBusy: boolean = true;
  @State registrationOpen: boolean = false;
  @State chatsOpen: boolean = false;
  private kvStore: SignalKeyValueStore = new SignalKeyValueStore();
  @State privacyMode: NotificationDisplayPrivacy = 'NAME_AND_MESSAGE';
  @State conversations: ConversationThreadRecord[] = [];
  @State benchOpen: boolean = false;
  @State benchTaskStatus: string = 'IDLE';
  @State benchTaskSummary: string = 'Select a Signal migration module below to verify.';

  aboutToAppear(): void {
    this.runProbe();
    this.readIdentity(false);
  }

  private async readIdentity(create: boolean): Promise<void> {
    this.identityBusy = true;
    this.identityError = '';
    try {
      const aci = create ? await this.aciIdentity.initialize() : await this.aciIdentity.publicKey();
      const pni = create ? await this.pniIdentity.initialize() : await this.pniIdentity.publicKey();
      if (aci && aci === pni) throw new Error('Signal identities must have separate keys');
      this.identityKey = aci;
      this.phoneIdentityKey = pni;
      this.aciPreKey = create ? await this.aciIdentity.initializeSignedPreKey() : await this.aciIdentity.storedSignedPreKey();
      this.pniPreKey = create ? await this.pniIdentity.initializeSignedPreKey() : await this.pniIdentity.storedSignedPreKey();
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const aciKyber = create ? await this.aciIdentity.initializeKyberPreKey(context.filesDir) :
        await this.aciIdentity.storedKyberPreKey(context.filesDir);
      const pniKyber = create ? await this.pniIdentity.initializeKyberPreKey(context.filesDir) :
        await this.pniIdentity.storedKyberPreKey(context.filesDir);
      this.aciKyberFingerprint = await kyberFingerprint(aciKyber);
      this.pniKyberFingerprint = await kyberFingerprint(pniKyber);
    } catch (error) {
      this.identityError = (error as Error).message || 'Unable to open Signal identity';
    } finally {
      this.identityBusy = false;
    }
  }

  private async runProbe(): Promise<void> {
    this.probeBusy = true;
    this.probeSummary = 'Probing packaged OHOS libsignal…';
    this.probeDetail = '';
    try {
      const status: SignalProbeStatus = await this.probe.run();
      this.probeOk = status.ok;
      this.probeSummary = status.summary;
      this.probeDetail = status.detail;
    } finally {
      this.probeBusy = false;
    }
  }

  private applyBenchResult(res: SignalBenchActionResult): void {
    this.benchTaskStatus = res.taskKey + ':' + res.statusTag;
    this.benchTaskSummary = res.summary;
  }

  build() {
    if (this.chatsOpen) {
      Conversations({ onBack: () => this.chatsOpen = false })
    } else if (this.registrationOpen) {
      ControlledRegistration({ onBack: () => {
        this.registrationOpen = false;
        this.readIdentity(false);
      } })
    } else if (this.benchOpen) {
      Scroll() {
        Column({ space: 10 }) {
          Row({ space: 10 }) {
            Button('Back').id('signal-bench-back').onClick(() => this.benchOpen = false)
            Text('Signal Migration Bench').id('signal-bench-title').fontSize(20).fontWeight(FontWeight.Medium)
          }
          Text(this.benchTaskStatus).id('signal-bench-status').fontSize(14).fontColor('#3A76F0')
          Text(this.benchTaskSummary).id('signal-bench-summary').fontSize(13).fontColor('#222222')
          Button('Run sig01 Media Keyboard').id('sig01-bench-run')
            .onClick(() => this.applyBenchResult(runMediaKeyboardBenchAction()))
          Button('Run sig02 Sticker Management').id('sig02-bench-run')
            .onClick(() => this.applyBenchResult(runStickerManagementBenchAction()))
          Button('Run sig03 Media Editor').id('sig03-bench-run')
            .onClick(() => this.applyBenchResult(runMediaEditorBenchAction()))
          Button('Run sig06 Numberless Registration').id('sig06-bench-run')
            .onClick(() => this.applyBenchResult(runNumberlessRegistrationBenchAction()))
          Button('Run sig07 Voice Waveforms').id('sig07-bench-run')
            .onClick(() => this.applyBenchResult(runVoiceWaveformBenchAction()))
          Button('Run sig08 Passkey 2FA').id('sig08-bench-run')
            .onClick(() => this.applyBenchResult(runPasskey2faBenchAction()))
          Button('Run sig09 Paged Viewer').id('sig09-bench-run')
            .onClick(() => this.applyBenchResult(runPagedMediaViewerBenchAction()))
        }
        .padding(16)
        .width('100%')
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')
      .height('100%')
    } else {
      Column({ space: 14 }) {
        Text('Signal').id('signal-brand').fontSize(28).fontWeight(FontWeight.Medium).fontColor('#3A76F0')
        if (CONTROLLED_REGISTRATION_ORIGIN) {
          Button('Open test registration').id('signal-registration-open').onClick(() => this.registrationOpen = true)
          Button('Chats').id('signal-chats-open').onClick(() => this.chatsOpen = true)
        }
        if (this.identityError) {
          Text(this.identityError).id('signal-identity-error')
          Button('Retry').enabled(!this.identityBusy).onClick(() => this.readIdentity(false))
        } else if (this.identityKey && this.phoneIdentityKey) {
          Text('Local identities ready').id('signal-identity-ready')
          Text('Account public key').fontSize(12)
          Text(this.identityKey).id('signal-identity-public-key').fontSize(12)
          Text('Phone number identity public key').fontSize(12)
          Text(this.phoneIdentityKey).id('signal-pni-public-key').fontSize(12)
          if (this.aciPreKey && this.pniPreKey) {
            Text('Signed pre-keys ready').id('signal-signed-prekeys-ready')
            Text(this.aciPreKey.publicKey).id('signal-aci-signed-prekey').fontSize(12)
            Text(this.pniPreKey.publicKey).id('signal-pni-signed-prekey').fontSize(12)
          }
          if (this.aciKyberFingerprint && this.pniKyberFingerprint) {
            Text('Kyber pre-keys ready').id('signal-kyber-prekeys-ready')
            Text(this.aciKyberFingerprint).id('signal-aci-kyber-prekey').fontSize(12)
            Text(this.pniKyberFingerprint).id('signal-pni-kyber-prekey').fontSize(12)
          }
          if (!this.aciPreKey || !this.pniPreKey || !this.aciKyberFingerprint || !this.pniKyberFingerprint) {
            Button('Prepare registration pre-keys').id('signal-prekey-create').enabled(!this.identityBusy)
              .onClick(() => this.readIdentity(true))
          }
        } else {
          Button('Prepare local identities').id('signal-identity-create').enabled(!this.identityBusy)
            .onClick(() => this.readIdentity(true))
        }

        Column({ space: 8 }) {
          Text('Native status').fontSize(14).fontColor('#666666')
          Text(this.probeSummary).id('signal-probe-summary').fontSize(18)
            .fontColor(this.probeOk ? '#1B7F4A' : '#8A1F11')
          Scroll() {
            Text(this.probeDetail.length > 0 ? this.probeDetail : '—')
              .id('signal-probe-detail')
              .fontSize(12)
              .fontColor('#333333')
              .width('100%')
          }.layoutWeight(1).width('100%')
          Row({ space: 8 }) {
            Button(this.probeBusy ? 'Probing…' : 'Re-run libsignal probe')
              .id('signal-probe-run')
              .enabled(!this.probeBusy)
              .onClick(() => this.runProbe())
            Button('Migration bench')
              .id('signal-bench-open')
              .onClick(() => this.benchOpen = true)
          }
          Text('Chats: ' + String(filterConversations(this.conversations, 'ALL').length) + ' · Screen security=' + String(defaultWindowSecurityPolicy().screenSecurityEnabled) + ' · Preview=' + formatNotificationPreview('Alice', 'Hi', this.privacyMode) + ' · Badges=' + String(defaultSignalBadges().length))
            .id('signal-p0p1-summary')
            .fontSize(11)
            .fontColor('#555555')
            .onClick(() => {
              this.kvStore.putString('privacy_mode', this.privacyMode);
            })
        }
        .width('100%')
        .layoutWeight(1)
        .padding(12)
        .backgroundColor('#F5F7FB')
        .borderRadius(8)
        .alignItems(HorizontalAlign.Start)

      }
      .padding(16)
      .width('100%')
      .height('100%')
      .alignItems(HorizontalAlign.Start)
    }
  }
}
