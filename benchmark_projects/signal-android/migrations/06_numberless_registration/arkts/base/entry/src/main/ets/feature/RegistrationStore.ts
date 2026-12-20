import { common } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';
function clone(value: Object): Record<string,Object> { return JSON.parse(JSON.stringify(value)) as Record<string,Object>; }
function object(value: Object | undefined): Record<string,Object> { return value !== null && typeof value === 'object' ? clone(value) : {}; }
const route = (name: string): string => `RegistrationRoute.${name}`;
const option = (name: string): string => `SignalLoginPaymentState.Option.${name}`;
const priceType = (name: string): string => `SignalLoginPaymentState.Price.${name}`;
export class RegistrationEnvironment {
  fixture: Record<string,Object> = {};
  effects: Record<string,Object>[] = [];
  orderedStates: Object[] = [];
  passwordManagerCredential: Record<string,Object> | null = null;
  purchaseBlobWrites: number = 0;
  purchaseBlobReads: number = 0;
  reset(): void { this.effects=[];this.orderedStates=[]; }
  effectCursor(): number { return this.effects.length; }
  effectsAfter(cursor: number): Record<string,Object>[] { return this.effects.slice(cursor); }
  record(name: string, fields: Record<string,Object> = {}): void { this.effects.push({name,count:1,...fields}); }
}
export class RegistrationRepository {
  constructor(readonly leaf: RegistrationEnvironment) {}
  effect(name: string, fields: Record<string,Object> = {}): void { this.leaf.record(name,fields); }
  ordered(value: Record<string,Object>): void { this.leaf.orderedStates.push(clone(value)); }
  availability(foreground: boolean = false): string {
    this.effect('getPaymentAvailability');
    return String((foreground ? this.leaf.fixture['nextAvailability'] : undefined) ?? this.leaf.fixture['googlePlayServices'] ?? this.leaf.fixture['paymentAvailability'] ?? 'PaymentAvailability.Available');
  }
  loadPrice(foreground: boolean = false): Record<string,Object> {
    this.effect('getLoginConfiguration');
    const configuration=object(this.leaf.fixture['serviceLoginConfiguration']);
    const product=object(this.leaf.fixture['billingProduct']);
    this.effect('queryOneTimeProduct',{productId:configuration['playProductId'] ?? product['productId'] ?? '',purchaseOptionId:product['purchaseOptionId'] ?? 'nonumber'});
    return {type:priceType('Available'),formattedPrice:(foreground ? this.leaf.fixture['nextPrice'] : undefined) ?? product['formattedPrice'] ?? ''};
  }
  ownedPurchase(): boolean { this.effect('queryUnconsumedPurchase',{productId:object(this.leaf.fixture['serviceLoginConfiguration'])['playProductId'] ?? '',purchaseOptionId:object(this.leaf.fixture['billingProduct'])['purchaseOptionId'] ?? 'nonumber'}); return this.leaf.fixture['ownedUnconsumedPurchase'] === true; }
  async persistPurchase(context: common.UIAbilityContext, value: Record<string,Object>): Promise<void> {
    const store=await preferences.getPreferences(context,'signal_numberless_purchase');
    await store.put('purchase',JSON.stringify(value));await store.flush();this.leaf.purchaseBlobWrites++;
  }
  async readPersistedPurchase(context: common.UIAbilityContext): Promise<Record<string,Object>> {
    this.effect('readInProgressRegistrationData',{backingIo:'production blob reopened',countAtLeast:1});
    const store=await preferences.getPreferences(context,'signal_numberless_purchase');
    const raw=await store.get('purchase','{}') as string;this.leaf.purchaseBlobReads++;return JSON.parse(raw) as Record<string,Object>;
  }
}
export class RegistrationStore {
  private value: Record<string,Object> = {};
  constructor(private readonly repository: RegistrationRepository) {}
  restore(given: Record<string,Object>): void { this.value=clone(given);if(this.value['route']===undefined)this.value['route']=given['entryRoute'] ?? route('SignalLoginPayment');if(this.value['selectedOption']===undefined)this.value['selectedOption']=option('Purchase'); }
  state(): Record<string,Object> { return clone(this.value); }
  // Baseline payment Initialize and Continue are upstream TODO branches.
  initializeSignalLoginPayment(): void {}
  continuePurchase(): void {}
  completeCancelledPurchase(): void {}
  foregroundPaymentScreen(): void {}
  completeSuccessfulPurchase(): void {}
  submitManualSaveConfirmation(): void { this.value['isLoggingIn']=true;this.repository.effect('networkLogin'); }
  requestUsernameSkip(): void { this.value['registrationComplete']=true;this.value['finalRegistrationCommitted']=true;this.value['route']=route('FullyComplete');this.repository.effect('emitRegistrationFlowEvent.RegistrationComplete'); }
  changeDiscriminator(value: string): void { this.value['discriminator']=value;this.value['isDiscriminatorUserSet']=value.length>0; }
  async retryOwnedPurchaseAfterReopen(context: common.UIAbilityContext): Promise<void> { await this.repository.readPersistedPurchase(context); }
  saveCredentialForReadback(): void {}
  requestReadback(): void { this.value['route']=route('AddUsername'); }
  completePasswordManagerReadback(): void {}
}
export class RegistrationPageOwner {
  readonly ownerId: string = `registration-owner-${Date.now()}`;
  private readonly leaf: RegistrationEnvironment=new RegistrationEnvironment();
  private repository: RegistrationRepository=new RegistrationRepository(this.leaf);
  private store: RegistrationStore=new RegistrationStore(this.repository);
  onChanged: () => void = (): void => {};
  private counts: Record<string,number> = {};
  context: common.UIAbilityContext | null = null;
  externalLeaf(): RegistrationEnvironment { return this.leaf; }
  appear(): void {}
  uiCount(id: string): number { return this.counts[id] ?? 0; }
  private changed(id: string = ''): void { if(id!=='')this.counts[id]=this.uiCount(id)+1;this.onChanged(); }
  prepare(given: Record<string,Object>): void { this.leaf.fixture=clone(given);this.repository=new RegistrationRepository(this.leaf);this.store=new RegistrationStore(this.repository);this.store.restore(given);this.leaf.reset();this.changed(); }
  open(): void { this.changed('open-registration'); }
  initializeSignalLoginPayment(): void { this.store.initializeSignalLoginPayment();this.changed('open-payment'); }
  async continuePurchase(): Promise<void> { if(this.state()['persistedSignalLoginPurchase']!==undefined && this.context!==null) await this.store.retryOwnedPurchaseAfterReopen(this.context);else this.store.continuePurchase();this.changed('continue-purchase'); }
  completeCancelledPurchase(): void { this.store.completeCancelledPurchase();this.changed(); }
  foregroundPaymentScreen(): void { this.store.foregroundPaymentScreen();this.changed(); }
  completeSuccessfulPurchase(): void { this.store.completeSuccessfulPurchase();this.changed(); }
  submitManualSaveConfirmation(): void { this.store.submitManualSaveConfirmation();this.changed('verify-manual'); }
  requestUsernameSkip(): void { this.store.requestUsernameSkip();this.changed('skip-username'); }
  changeDiscriminator(value: string): void { this.store.changeDiscriminator(value);this.changed('discriminator'); }
  async persistPurchaseContext(context: common.UIAbilityContext,value: Record<string,Object>): Promise<void> { await this.repository.persistPurchase(context,value); }
  recreate(): void { const state=this.state();this.repository=new RegistrationRepository(this.leaf);this.store=new RegistrationStore(this.repository);this.store.restore(state);this.changed(); }
  saveCredentialForReadback(): void { this.store.saveCredentialForReadback();this.changed('save-password'); }
  requestReadback(): void { this.store.requestReadback();this.changed('confirm-saved'); }
  completePasswordManagerReadback(): void { this.store.completePasswordManagerReadback();this.changed(); }
  state(): Record<string,Object> { return this.store.state(); }
}
