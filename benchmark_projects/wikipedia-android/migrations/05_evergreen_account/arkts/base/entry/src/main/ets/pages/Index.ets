import { common } from '@kit.AbilityKit';
import { CallbackEvergreenPageOwner, EvergreenPageOwner } from '../integration/EvergreenPageIntegration';
import { EvergreenStore } from '../model/EvergreenStore';

@Entry
@Component
struct Index {
  @State surface: string = 'main';
  @State visible: boolean = false;
  @State account: string = 'logged_out';
  @State impressions: number = 0;
  @State lastImpressionDate: string = '';
  @State authLeafPending: boolean = false;
  @State liveStep: string = 'Ready';
  @State statusJson: string = '{}';
  private store: EvergreenStore = new EvergreenStore();
  private runtimeOwnerId: string = 'EvergreenIndex:' + String(Date.now());

  async aboutToAppear(): Promise<void> {
  }

  private syncUi(stepLabel?: string, keepAuthPending?: boolean): void {
    const state = this.store.currentState();
    const persistence = this.store.currentPersistence();
    this.surface = String(state['surface'] ?? 'main');
    this.visible = state['visible'] === true;
    this.account = String(state['account'] ?? 'logged_out');
    this.impressions = Number(persistence['impressions'] ?? 0);
    this.lastImpressionDate = String(persistence['lastImpressionDate'] ?? '');
    if (keepAuthPending !== true) {
      this.authLeafPending = state['authLeafPending'] === true;
    }
    this.statusJson = JSON.stringify(state, null, 2);
    if (stepLabel !== undefined) {
      this.liveStep = stepLabel;
    }
  }

  private async dispatchUi(event: Record<string, Object>, stepLabel: string, keepAuthPending?: boolean): Promise<void> {
    await this.store.dispatch(event);
    this.syncUi(stepLabel, keepAuthPending);
  }

  createRuntimeOwner(): EvergreenPageOwner {
    const store = this.store;
    const ownerId = this.runtimeOwnerId;
    return new CallbackEvergreenPageOwner(
      async (context, input): Promise<void> => {
        await store.mount(context, input);
        this.syncUi('mounted given');
      },
      async (event): Promise<void> => {
        await store.dispatch(event);
        this.syncUi('step: ' + String(event['name'] ?? ''));
      },
      async (): Promise<boolean> => store.ordinaryLaunchWouldShow(),
      (): Record<string, Object> => store.currentState(), (): Record<string, Object> => store.currentPersistence(),
      (): Record<string, Object> => store.currentDecision(), (): Record<string, Object> => store.currentDecisionAfterRelaunch(),
      (): Record<string, Object> => store.currentRouting(), (): string[] => store.currentHistoryDays(),
      (): boolean => store.featureAvailable(), (): string => ownerId
    );
  }

  build() {
    Column({ space: 12 }) {
      Text('Wikipedia')
        .fontSize(26)
        .fontWeight(FontWeight.Bold)
        .width('100%')
      Text('Step: ' + this.liveStep)
        .fontSize(12)
        .fontColor('#2563EB')
        .width('100%')

      Scroll() {
        Column({ space: 10 }) {
          Text('Surface: ' + this.surface + ' | visible=' + String(this.visible))
            .fontSize(14)
            .width('100%')
          Text('Account: ' + this.account + ' | impressions=' + String(this.impressions) + ' | lastDate=' + this.lastImpressionDate)
            .fontSize(13)
            .width('100%')

          Button('Open article deep link')
            .id('open_deep_link_btn')
            .width('100%')
            .onClick(() => {
              void this.dispatchUi({ 'name': 'openExternalArticleDeepLink' }, 'ui: openExternalArticleDeepLink');
            })
          Button('Create account')
            .id('create_account_btn')
            .width('100%')
            .onClick(() => {
              this.authLeafPending = true;
              void this.dispatchUi({ 'name': 'startCreateAccount' }, 'ui: startCreateAccount', true);
            })
          Button('Maybe later')
            .id('maybe_later_btn')
            .width('100%')
            .onClick(() => {
              void this.dispatchUi({ 'name': 'maybeLater' }, 'ui: maybeLater');
            })
          Button('Close')
            .id('permanent_close_btn')
            .width('100%')
            .onClick(() => {
              void this.dispatchUi({ 'name': 'pressPermanentCloseAndRelaunch' }, 'ui: pressPermanentCloseAndRelaunch');
            })

          if (this.authLeafPending) {
            Column({ space: 8 }) {
              Text('External Registration Leaf')
                .fontSize(14)
                .fontWeight(FontWeight.Bold)
                .width('100%')
              Button('Complete registration')
                .id('auth_success_permanent_account_btn')
                .width('100%')
                .onClick(() => {
                  this.authLeafPending = false;
                  void this.dispatchUi(
                    { 'name': 'createAccountAndCompleteSuccessfully', 'authenticationLeafResult': 'success_permanent_account' },
                    'ui: auth_success_permanent_account'
                  );
                })
              Button('Cancel registration')
                .id('auth_cancelled_btn')
                .width('100%')
                .onClick(() => {
                  this.authLeafPending = false;
                  void this.dispatchUi(
                    { 'name': 'createAccountAndCompleteSuccessfully', 'authenticationLeafResult': 'cancelled' },
                    'ui: auth_cancelled'
                  );
                })
            }
            .width('100%')
            .padding(10)
            .backgroundColor('#F3F4F6')
          }

          Text(this.statusJson)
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
