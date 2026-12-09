import { common } from '@kit.AbilityKit';
import { jsonMap, JsonMap, PasskeyPageOwner } from '../feature/PasskeyPageOwner';
import { registerPasskeyPageOwner } from '../integration/PageOwnerRegistry';

@Entry
@Component
struct Index {
  @StorageProp('appManagedByHarness') managedByHarness: boolean = false;
  @StorageProp('appLiveStep') liveStep: string = 'Ready';
  @StorageProp('appLiveSummary') @Watch('onSnapshotChanged') summary: string = '{}';
  @StorageProp('appUiRevision') @Watch('onSnapshotChanged') uiRevision: number = 0;

  @State dialogText: string = 'Dialog: none';
  @State verificationText: string = 'Verification step: none | verified=false';
  @State reminderText: string = 'Legacy authenticator only=true';
  @State status: string = '{}';

  private owner?: PasskeyPageOwner;

  async aboutToAppear(): Promise<void> {
    const context = getContext(this) as common.UIAbilityContext;
    const owner = await PasskeyPageOwner.create(context, jsonMap());
    this.owner = owner;
    registerPasskeyPageOwner(owner);
    AppStorage.setOrCreate('appScreenOwner', owner);
    if (!this.managedByHarness) {
      this.syncFromOwner('Ready');
    } else if (this.summary.length > 2) {
      this.parseSummary(this.summary);
    }
  }

  onSnapshotChanged(): void {
    this.parseSummary(this.summary);
  }

  private syncFromOwner(step: string): void {
    if (this.owner === undefined) {
      return;
    }
    const text = JSON.stringify(this.owner.currentSnapshot());
    AppStorage.setOrCreate('appLiveStep', step);
    AppStorage.setOrCreate('appLiveSummary', text);
    AppStorage.setOrCreate('appUiRevision', (AppStorage.get<number>('appUiRevision') ?? 0) + 1);
    this.parseSummary(text);
  }

  private async dispatchUi(event: JsonMap, label: string): Promise<void> {
    if (this.owner === undefined) {
      return;
    }
    await this.owner.dispatch(event);
    this.syncFromOwner(label);
  }

  private parseSummary(raw: string): void {
    if (raw.length === 0 || raw[0] !== '{') {
      return;
    }
    try {
      const snap = JSON.parse(raw) as JsonMap;
      const stateObj = snap['state'];
      const state: JsonMap = (stateObj !== undefined && stateObj !== null && !Array.isArray(stateObj))
        ? (stateObj as JsonMap)
        : jsonMap();
      const persObj = snap['persistence'];
      const persistence: JsonMap = (persObj !== undefined && persObj !== null && !Array.isArray(persObj))
        ? (persObj as JsonMap)
        : jsonMap();
      const verified = persistence['verified'] === true;
      const actions = Array.isArray(snap['actions']) ? (snap['actions'] as Object[]).length : 0;
      const effects = Array.isArray(snap['effects']) ? (snap['effects'] as Object[]).length : 0;

      const rawDialog = state['dialog'];
      if (rawDialog !== undefined && rawDialog !== null && !Array.isArray(rawDialog) && typeof rawDialog === 'object') {
        const d = rawDialog as JsonMap;
        const name = typeof d['name'] === 'string' ? (d['name'] as string) : 'dialog';
        const maxM = typeof d['maxMethods'] === 'number' ? (d['maxMethods'] as number) : 0;
        this.dialogText = `Dialog: ${name} (max=${maxM})`;
      } else {
        this.dialogText = `Dialog: ${typeof rawDialog === 'string' ? rawDialog : 'none'}`;
      }

      const rawStep = state['step'];
      const stepName = (rawStep !== undefined && rawStep !== null && !Array.isArray(rawStep) && typeof rawStep === 'object')
        ? (typeof (rawStep as JsonMap)['name'] === 'string' ? ((rawStep as JsonMap)['name'] as string) : 'none')
        : 'none';
      this.verificationText = `Verification step: ${stepName} | verified=${verified} | actions=${actions} | effects=${effects}`;

      if (state['visible'] !== undefined) {
        const vis = state['visible'] === true;
        const intDays = typeof state['intervalDays'] === 'number' ? (state['intervalDays'] as number) : 0;
        const snzDays = typeof state['snoozeDays'] === 'number' ? (state['snoozeDays'] as number) : 0;
        this.reminderText = `Reminder visible=${vis} intervalDays=${intDays} snoozeDays=${snzDays}`;
      } else {
        const legacy = state['legacyAuthenticatorOnly'] === true;
        this.reminderText = `Legacy authenticator only=${legacy}`;
      }
      this.status = JSON.stringify(state, null, 2);
    } catch (_err) {
    }
  }

  build() {
    Column({ space: 12 }) {
      Text('Account security (v8.30.3 base)')
        .fontSize(22)
        .fontWeight(FontWeight.Bold)
        .width('100%')
      Text(`Step: ${this.liveStep}`)
        .fontSize(12)
        .fontColor('#2563EB')
        .width('100%')

      Scroll() {
        Column({ space: 12 }) {
          Button('Set up passkey')
            .id('set_up_passkey_btn')
            .width('100%')
            .onClick(() => {
              void this.dispatchUi(jsonMap(['name'], ['setUpPasskey']), 'ui: setUpPasskey');
            })
          Button('Verify passkey')
            .id('verify_passkey_btn')
            .width('100%')
            .onClick(() => {
              void this.dispatchUi(jsonMap(['name'], ['selectPasskey']), 'ui: selectPasskey');
            })
          Text(this.dialogText)
            .fontSize(13)
            .width('100%')
          Text(this.verificationText)
            .fontSize(13)
            .width('100%')
          Text(this.reminderText)
            .fontSize(13)
            .width('100%')
          Text(this.status)
            .fontSize(11)
            .width('100%')
            .padding(12)
            .backgroundColor('#EEF2F7')
        }
        .width('100%')
      }
      .align(Alignment.TopStart)
      .layoutWeight(1)
      .width('100%')
    }
    .width('100%')
    .height('100%')
    .padding(20)
    .backgroundColor('#FAFAFC')
  }
}
