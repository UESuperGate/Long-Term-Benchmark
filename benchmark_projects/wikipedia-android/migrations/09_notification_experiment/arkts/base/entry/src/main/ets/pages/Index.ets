import { common } from '@kit.AbilityKit';
import { CallbackFeaturePageOwner, FeatureEffect, FeatureInput, FeatureLeaf, FeaturePageOwner } from '../integration/FeaturePageIntegration';
import { FeatureStore } from '../model/FeatureStore';
class LocalLeaf implements FeatureLeaf { emit(_effect: FeatureEffect): void {} }
function record(value: string): Record<string, Object> { return JSON.parse(value) as Record<string, Object>; }

@Entry
@Component
struct Index {
  @State status: string = 'Waiting for notification updates';
  @State retryVisible: boolean = false;
  private store: FeatureStore = new FeatureStore();
  private runtimeOwnerId: string = 'NotificationExpIndex:' + String(Date.now());
  private runtimeOwner?: FeaturePageOwner;
  async aboutToAppear(): Promise<void> {
    const context = getContext(this) as common.UIAbilityContext;
    const input: FeatureInput = { sessionId: 'normal-launch', state: record('{"surface":"main"}'), persistence: record('{}'), external: record('{}'), leaf: new LocalLeaf() };
    await this.createRuntimeOwner().mount(context, input);
  }
  createRuntimeOwner(): FeaturePageOwner {
    if (this.runtimeOwner !== undefined) return this.runtimeOwner;
    const store = this.store;
    const ownerId = this.runtimeOwnerId;
    this.runtimeOwner = new CallbackFeaturePageOwner(
      async (context, input) => { await store.mount(context, input); this.renderState(); },
      async (event) => { await store.dispatch(event); this.renderState(); },
      () => store.currentState(), () => store.currentPersistence(),
      () => store.featureAvailable(), () => ownerId);
    return this.runtimeOwner;
  }
  private renderState(): void {
    const state = this.store.currentState();
    this.retryVisible = this.store.featureAvailable() && state['retryVisible'] === true;
    this.status = 'Notifications: ' + (state['notificationPosted'] === true ? 'sent' : 'waiting');
    if (state['eligible'] !== undefined) this.status += '\nEligible: ' + String(state['eligible']);
    if (state['groupName'] !== undefined) this.status += '\nGroup: ' + String(state['groupName']);
    if (state['scheduledLocal'] !== undefined) this.status += '\nScheduled: ' + String(state['scheduledLocal']);
    if (state['postError'] !== undefined) this.status += '\n' + String(state['postError']);
  }
  build() {
    Column({ space: 18 }) {
      Text('Recommended reading notifications').fontSize(24).fontWeight(FontWeight.Bold)
      Text(this.status).fontSize(18)
      if (this.retryVisible) {
        Button('Retry notification').id('retry_notification_btn')
          .onClick(() => { void this.createRuntimeOwner().dispatch(record('{"name":"retryExperimentNotification"}')); })
      }
    }.width('100%').height('100%').padding(24)
  }
}
