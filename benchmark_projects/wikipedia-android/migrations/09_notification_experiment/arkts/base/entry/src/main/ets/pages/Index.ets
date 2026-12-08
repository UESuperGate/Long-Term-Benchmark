import { common } from '@kit.AbilityKit';
import { CallbackFeaturePageOwner, FeatureEffect, FeatureInput, FeatureLeaf, FeaturePageOwner } from '../integration/FeaturePageIntegration';
import { FeatureStore } from '../model/FeatureStore';

class LocalLeaf implements FeatureLeaf { emit(effect: FeatureEffect): void {} }
function record(value: string): Record<string, Object> { return JSON.parse(value) as Record<string, Object>; }

@Entry
@Component
struct Index {
  @State status: string = 'ready';
  private store: FeatureStore = new FeatureStore();
  private runtimeOwnerId: string = 'NotificationExpIndex:' + String(Date.now());
  async aboutToAppear(): Promise<void> {
    const context = getContext(this) as common.UIAbilityContext;
    const input: FeatureInput = { sessionId: 'normal-launch', state: record('{"surface":"main"}'), persistence: record('{}'), external: record('{}'), leaf: new LocalLeaf() };
    await this.createRuntimeOwner().mount(context, input);
  }
  createRuntimeOwner(): FeaturePageOwner { const store = this.store; const ownerId = this.runtimeOwnerId; return new CallbackFeaturePageOwner(async (context, input) => { await store.mount(context, input); this.status = JSON.stringify(store.currentState()); }, async (event) => { await store.dispatch(event); this.status = JSON.stringify(store.currentState()); }, () => store.currentState(), () => store.currentPersistence(), () => store.featureAvailable(), () => ownerId); }
  build() { Column({ space: 18 }) { Text('Wikipedia — Recommended-reading notification experiment V1').fontSize(28).fontWeight(FontWeight.Bold); Text(this.status).fontSize(16); Button('Primary action').onClick(() => { void this.store.dispatch(record('{"name":"primaryAction"}')).then(() => { this.status = JSON.stringify(this.store.currentState()); }); }); }.width('100%').height('100%').padding(24) }
}
