import { common } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';
import { FeatureEffect, FeatureInput, FeatureLeaf } from '../integration/FeaturePageIntegration';

function clone(value: Record<string, Object>): Record<string, Object> { return JSON.parse(JSON.stringify(value)) as Record<string, Object>; }

export class FeatureStore {
  private state: Record<string, Object> = {};
  private persistence: Record<string, Object> = {};
  private external: Record<string, Object> = {};
  private leaf?: FeatureLeaf;
  private store?: preferences.Preferences;
  private available: boolean = false;
  async mount(context: common.UIAbilityContext, input: FeatureInput): Promise<void> { this.state = clone(input.state); this.state['sessionId'] = input.sessionId; this.persistence = clone(input.persistence); this.external = clone(input.external); this.leaf = input.leaf; this.store = await preferences.getPreferences(context, '09_notification_experiment'); await this.store.clear(); await this.persist(); }
  private emit(effect: FeatureEffect): void { this.leaf?.emit(effect); }
  private async persist(): Promise<void> { await this.store?.put('snapshot', JSON.stringify(this.persistence)); await this.store?.flush(); }
  async dispatch(event: Record<string, Object>): Promise<void> { const name = String(event['name']); if (!this.available) return;

  }
  currentState(): Record<string, Object> { return clone(this.state); }
  currentPersistence(): Record<string, Object> { return clone(this.persistence); }
  featureAvailable(): boolean { return this.available; }
}
