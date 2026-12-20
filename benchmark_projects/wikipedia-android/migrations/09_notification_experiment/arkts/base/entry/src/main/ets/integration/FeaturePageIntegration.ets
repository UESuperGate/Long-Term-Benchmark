import { common } from '@kit.AbilityKit';

export interface FeatureEffect { name: string; attempt?: number; result?: string; source?: string; defaultMilestone?: boolean; count?: number; positionMillis?: number; reason?: string; code?: string; index?: number; flow?: string; slideId?: string; localTime?: string; }
export interface FeatureLeaf { emit(effect: FeatureEffect): void; }
export interface FeatureInput { sessionId: string; state: Record<string, Object>; persistence: Record<string, Object>; external: Record<string, Object>; leaf: FeatureLeaf; }
export interface FeaturePageOwner { mount(context: common.UIAbilityContext, input: FeatureInput): Promise<void>; dispatch(event: Record<string, Object>): Promise<void>; currentState(): Record<string, Object>; currentPersistence(): Record<string, Object>; featureAvailable(): boolean; ownerId(): string; }

export class CallbackFeaturePageOwner implements FeaturePageOwner {
  private mountAction: (context: common.UIAbilityContext, input: FeatureInput) => Promise<void>;
  private dispatchAction: (event: Record<string, Object>) => Promise<void>;
  private stateReader: () => Record<string, Object>;
  private persistenceReader: () => Record<string, Object>;
  private featureReader: () => boolean;
  private ownerReader: () => string;
  private invoked: string[] = [];

  constructor(
    mountAction: (context: common.UIAbilityContext, input: FeatureInput) => Promise<void>,
    dispatchAction: (event: Record<string, Object>) => Promise<void>,
    stateReader: () => Record<string, Object>,
    persistenceReader: () => Record<string, Object>,
    featureReader: () => boolean,
    ownerReader: () => string
  ) {
    this.mountAction = mountAction;
    this.dispatchAction = dispatchAction;
    this.stateReader = stateReader;
    this.persistenceReader = persistenceReader;
    this.featureReader = featureReader;
    this.ownerReader = ownerReader;
  }

  mount(context: common.UIAbilityContext, input: FeatureInput): Promise<void> {
    this.invoked = ['mount'];
    AppStorage.setOrCreate('appInvokedMethods', JSON.stringify(this.invoked));
    return this.mountAction(context, input);
  }

  dispatch(event: Record<string, Object>): Promise<void> {
    this.invoked.push(String(event['name'] ?? ''));
    AppStorage.setOrCreate('appInvokedMethods', JSON.stringify(this.invoked));
    return this.dispatchAction(event);
  }

  currentState(): Record<string, Object> { return this.stateReader(); }
  currentPersistence(): Record<string, Object> { return this.persistenceReader(); }
  featureAvailable(): boolean { return this.featureReader(); }
  ownerId(): string { return this.ownerReader(); }
}
