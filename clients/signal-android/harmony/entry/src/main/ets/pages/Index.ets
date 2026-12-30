import { ClientShell } from './ClientShell';
import { DeviceIdentityVault } from '../platform/IdentityVault';
import { ControlledAccountAuthority } from '../platform/AccountAuthority';
import { confirmDevice } from '../platform/DeviceConfirmation';
import { IdentityPanel } from '../components/IdentityPanel';
import { Welcome } from './Welcome';
import { SignalProbe, SignalProbeStatus } from '../platform/SignalProbe';
import { LocalIdentity, PublicSignedPreKey } from '../platform/LocalIdentity';
import { common } from '@kit.AbilityKit';
import crypto from '@ohos.security.cryptoFramework';
import util from '@ohos.util';
import { CONTROLLED_REGISTRATION_ORIGIN } from '../platform/RegistrationProfile';
import { ControlledRegistration } from './ControlledRegistration';
import { Conversations } from './Conversations';
import { SignalChatView, SignalSettingsView } from './SignalWorkspaceViews';
import { defaultWindowSecurityPolicy } from '../core/SignalAppAndCore';
import { SignalKeyValueStore } from '../core/SignalStorageAndDatabase';
import { NotificationDisplayPrivacy, defaultSignalBadges } from '../core/SignalNotificationsAndPayments';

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
  @State activeView: string = CONTROLLED_REGISTRATION_ORIGIN ? 'client' : 'welcome';
  @State selectedContact: string = 'Note to Self';
  private kvStore: SignalKeyValueStore = new SignalKeyValueStore();
  @State privacyMode: NotificationDisplayPrivacy = 'NAME_AND_MESSAGE';
  @State localThreads: string[] = ['Note to Self', 'Saved media'];
  private readEpoch: number = 0;
  private accountAuthority: ControlledAccountAuthority = new ControlledAccountAuthority();

  private openWorkspace(): void {
    this.activeView = 'client';
    const ticket = ++this.readEpoch;
    new DeviceIdentityVault().read().then(record => {
      if (ticket === this.readEpoch) this.localThreads = ['Note to Self', 'Saved media'].concat(record.contacts);
    }).catch(() => {
      if (ticket === this.readEpoch) this.localThreads = ['Note to Self', 'Saved media'];
    });
  }

  aboutToAppear(): void {
    this.restoreAccount();
    this.runProbe();
    this.readIdentity(false);
  }

  private async restoreAccount(): Promise<void> {
    try {
      this.accountAuthority.confirmUser = confirmDevice;
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      await this.accountAuthority.initialize(context.filesDir);
      const record = await new DeviceIdentityVault().read();
      if (record.owner && record.owner === this.accountAuthority.currentAccount()) this.openWorkspace();
    } catch (error) {
      this.identityError = 'Account session could not be restored.';
    }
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
    if (this.activeView === 'welcome') {
      Welcome({ onNext: (route: string) => { this.activeView = route; } })
    } else if (this.chatsOpen) {
      Conversations({ onBack: () => this.chatsOpen = false })
    } else if (this.registrationOpen) {
      ControlledRegistration({ onBack: () => {
        this.registrationOpen = false;
        this.readIdentity(false);
      } })
    } else if (this.activeView === 'client') {
      ClientShell({ authority: this.accountAuthority, summary: this.probeSummary, ok: this.probeOk,
        probing: this.probeBusy, probe: () => { void this.runProbe(); },
        phoneRegistration: () => { this.registrationOpen = true; }, register: () => { this.activeView = 'register'; } })
    } else if (this.activeView === 'chat') {
      SignalChatView({
        contactName: this.selectedContact,
        onBack: () => { this.openWorkspace(); },
      })
    } else if (this.activeView === 'settings') {
      SignalSettingsView({
        authority: this.accountAuthority,
        probeSummary: this.probeSummary,
        probeOk: this.probeOk,
        probeBusy: this.probeBusy,
        onRunProbe: () => { void this.runProbe(); },
        onBack: () => { this.openWorkspace(); },
      })
    } else if (this.activeView === 'register' || this.activeView === 'recover') {
      IdentityPanel({
        mode: this.activeView,
        authority: this.accountAuthority,
        onLocal: () => { this.openWorkspace(); },
        onBack: () => { this.activeView = this.accountAuthority.currentAccount() ? 'client' : (CONTROLLED_REGISTRATION_ORIGIN ? 'client' : 'welcome'); },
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
            .id('legacy-signal-brand')
            .fontSize(22)
            .fontWeight(FontWeight.Medium)
            .fontColor('#FFFFFF')
            .layoutWeight(1)
          Button('Register')
            .id('legacy-sig-reg-open')
            .height(30)
            .fontSize(12)
            .fontColor('#FFFFFF')
            .backgroundColor('#2558C4')
            .onClick(() => { this.activeView = 'register'; })
          Button('Settings')
            .id('legacy-sig-settings-open')
            .height(30)
            .fontSize(12)
            .fontColor('#FFFFFF')
            .backgroundColor('#2558C4')
            .onClick(() => { this.activeView = 'settings'; })
        }
        .width('100%')
        .height(56)
        .justifyContent(FlexAlign.Start)
        .padding({ left: 14, right: 14 })
        .backgroundColor('#3A76F0')

        List() {
          ForEach(this.localThreads, (name: string, index: number) => {
            ListItem() {
              Row({ space: 12 }) {
                Text(name.slice(0, 2).toUpperCase()).fontSize(15).fontWeight(FontWeight.Medium)
                  .textAlign(TextAlign.Center).fontColor('#FFFFFF').backgroundColor('#2558C4')
                  .width(44).height(44).borderRadius(22)
                Column({ space: 4 }) {
                  Text(name).fontSize(17).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                  Text(index < 2 ? 'Private workspace on this device' : 'Saved username · local drafts only')
                    .fontSize(13).fontColor('#545863')
                }.alignItems(HorizontalAlign.Start).layoutWeight(1)
              }.width('100%').justifyContent(FlexAlign.Start).padding(14)
              .id(index === 0 ? 'sig-chat-note' : 'local-thread-' + String(index))
              .onClick(() => {
                this.selectedContact = name;
                this.activeView = 'chat';
              })
            }
          }, (name: string) => name)
        }.width('100%').layoutWeight(2).divider({ strokeWidth: 1, color: '#EDF0F6', startMargin: 70 })

        if (CONTROLLED_REGISTRATION_ORIGIN) {
          Row({ space: 8 }) {
            Button('Open test registration').id('legacy-signal-registration-open').height(32).fontSize(12)
              .onClick(() => this.registrationOpen = true)
            Button('Chats').id('legacy-signal-chats-open').height(32).fontSize(12)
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

