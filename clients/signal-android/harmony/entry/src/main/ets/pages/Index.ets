import { SignalProbe, SignalProbeStatus } from '../platform/SignalProbe';
import { LocalIdentity, PublicSignedPreKey } from '../platform/LocalIdentity';
import { common } from '@kit.AbilityKit';
import crypto from '@ohos.security.cryptoFramework';
import util from '@ohos.util';
import { CONTROLLED_REGISTRATION_ORIGIN } from '../platform/RegistrationProfile';
import { ControlledRegistration } from './ControlledRegistration';
import { Conversations } from './Conversations';
import { SignalChatView, SignalNumberlessRegView, SignalSettingsView } from './SignalWorkspaceViews';
import { defaultWindowSecurityPolicy } from '../core/SignalAppAndCore';
import { SignalKeyValueStore } from '../core/SignalStorageAndDatabase';
import { NotificationDisplayPrivacy, defaultSignalBadges, formatNotificationPreview } from '../core/SignalNotificationsAndPayments';
import { ConversationThreadRecord, filterConversations } from '../core/SignalConversationsAndMessaging';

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
  @State activeView: string = 'home';
  @State selectedContact: string = 'Note to Self';
  private kvStore: SignalKeyValueStore = new SignalKeyValueStore();
  @State privacyMode: NotificationDisplayPrivacy = 'NAME_AND_MESSAGE';
  @State conversations: ConversationThreadRecord[] = [];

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

  build() {
    if (this.chatsOpen) {
      Conversations({ onBack: () => this.chatsOpen = false })
    } else if (this.registrationOpen) {
      ControlledRegistration({ onBack: () => {
        this.registrationOpen = false;
        this.readIdentity(false);
      } })
    } else if (this.activeView === 'chat') {
      SignalChatView({
        contactName: this.selectedContact,
        onBack: () => { this.activeView = 'home'; },
      })
    } else if (this.activeView === 'settings') {
      SignalSettingsView({
        probeSummary: this.probeSummary,
        probeOk: this.probeOk,
        probeBusy: this.probeBusy,
        onRunProbe: () => { void this.runProbe(); },
        onBack: () => { this.activeView = 'home'; },
      })
    } else if (this.activeView === 'register') {
      SignalNumberlessRegView({
        onBack: () => { this.activeView = 'home'; },
      })
    } else {
      Column() {
        // Signal Chats Home Top Bar
        Row({ space: 12 }) {
          Text('SG')
            .width(34)
            .height(34)
            .borderRadius(17)
            .backgroundColor('#2558C4')
            .fontColor('#FFFFFF')
            .fontSize(13)
            .fontWeight(FontWeight.Bold)
            .textAlign(TextAlign.Center)
            .onClick(() => { this.activeView = 'settings'; })
          Text('Signal')
            .id('signal-brand')
            .fontSize(22)
            .fontWeight(FontWeight.Medium)
            .fontColor('#FFFFFF')
            .layoutWeight(1)
          Button('Register')
            .id('sig-reg-open')
            .height(30)
            .fontSize(12)
            .fontColor('#FFFFFF')
            .backgroundColor('#2558C4')
            .onClick(() => { this.activeView = 'register'; })
          Button('Settings')
            .id('sig-settings-open')
            .height(30)
            .fontSize(12)
            .fontColor('#FFFFFF')
            .backgroundColor('#2558C4')
            .onClick(() => { this.activeView = 'settings'; })
        }
        .width('100%')
        .height(56)
        .padding({ left: 14, right: 14 })
        .backgroundColor('#3A76F0')

        // Conversation Threads
        Column() {
          Row({ space: 12 }) {
            Text('NS')
              .width(46)
              .height(46)
              .borderRadius(23)
              .backgroundColor('#3A76F0')
              .fontColor('#FFFFFF')
              .fontSize(15)
              .fontWeight(FontWeight.Bold)
              .textAlign(TextAlign.Center)
            Column({ space: 3 }) {
              Text('Note to Self')
                .fontSize(16)
                .fontWeight(FontWeight.Medium)
                .fontColor('#1A1A1A')
              Text('sunset_clip.mp4 · Voice note')
                .fontSize(13)
                .fontColor('#6D757E')
            }.layoutWeight(1).alignItems(HorizontalAlign.Start)
            Text('10:15').fontSize(12).fontColor('#8E959E')
          }
          .id('sig-chat-note')
          .width('100%')
          .padding({ left: 16, right: 16, top: 12, bottom: 12 })
          .backgroundColor('#FFFFFF')
          .onClick(() => {
            this.selectedContact = 'Note to Self';
            this.activeView = 'chat';
          })

          Divider().color('#F0F2F5').strokeWidth(1).padding({ left: 74 })

          Row({ space: 12 }) {
            Text('AL')
              .width(46)
              .height(46)
              .borderRadius(23)
              .backgroundColor('#2E8540')
              .fontColor('#FFFFFF')
              .fontSize(15)
              .fontWeight(FontWeight.Bold)
              .textAlign(TextAlign.Center)
            Column({ space: 3 }) {
              Text('Alice')
                .fontSize(16)
                .fontWeight(FontWeight.Medium)
                .fontColor('#1A1A1A')
              Text(formatNotificationPreview('Alice', 'Voice message (0:18)', this.privacyMode))
                .fontSize(13)
                .fontColor('#6D757E')
            }.layoutWeight(1).alignItems(HorizontalAlign.Start)
            Text('09:40').fontSize(12).fontColor('#8E959E')
          }
          .id('sig-chat-alice')
          .width('100%')
          .padding({ left: 16, right: 16, top: 12, bottom: 12 })
          .backgroundColor('#FFFFFF')
          .onClick(() => {
            this.selectedContact = 'Alice';
            this.activeView = 'chat';
          })
        }
        .width('100%')

        if (CONTROLLED_REGISTRATION_ORIGIN) {
          Row({ space: 8 }) {
            Button('Open test registration').id('signal-registration-open').height(32).fontSize(12)
              .onClick(() => this.registrationOpen = true)
            Button('Chats').id('signal-chats-open').height(32).fontSize(12)
              .onClick(() => this.chatsOpen = true)
          }.padding({ left: 16, right: 16, top: 10 })
        }

        Scroll() {
          Column({ space: 8 }) {
            if (this.identityError) {
              Text(this.identityError).id('signal-identity-error').fontSize(12)
              Button('Retry').enabled(!this.identityBusy).onClick(() => this.readIdentity(false))
            } else if (this.identityKey && this.phoneIdentityKey) {
              Text('Local identities ready').id('signal-identity-ready').fontSize(12).fontColor('#1B7F4A')
              Text(this.identityKey).id('signal-identity-public-key').fontSize(11).fontColor('#555555')
            } else {
              Button('Prepare local identities').id('signal-identity-create').height(32).fontSize(12)
                .enabled(!this.identityBusy).onClick(() => this.readIdentity(true))
            }
            Text('Screen security=' + String(defaultWindowSecurityPolicy().screenSecurityEnabled) + ' · Badges=' + String(defaultSignalBadges().length) + ' · ' + this.probeSummary)
              .id('signal-p0p1-summary')
              .fontSize(11)
              .fontColor('#666666')
              .onClick(() => {
                this.kvStore.putString('privacy_mode', this.privacyMode);
              })
          }
          .width('100%')
          .padding(16)
          .alignItems(HorizontalAlign.Start)
        }
        .layoutWeight(1)
        .width('100%')
        .backgroundColor('#F5F7FB')
      }
      .width('100%')
      .height('100%')
    }
  }
}
