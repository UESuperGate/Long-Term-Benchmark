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
  restore(given: Record<string,Object>): void {
    this.value=clone(given);
    if (this.value['route'] === undefined) this.value['route']=given['entryRoute'] ?? route('SignalLoginPayment');
    if (this.value['selectedOption'] === undefined) this.value['selectedOption']=option('Purchase');
  }
  state(): Record<string,Object> { return clone(this.value); }
  initializeSignalLoginPayment(): void {
    const available=this.repository.availability();
    const terminal=['ServiceInvalid','ServiceMissing','Unsupported'].some((name: string): boolean => available.endsWith(name));
    const price: Object=available === 'PaymentAvailability.Available' ? this.repository.loadPrice() : priceType(terminal ? 'Unavailable' : 'TransientError');
    const owned=this.repository.ownedPurchase();
    const canPurchase=owned || available === 'PaymentAvailability.Available';
    this.value['paymentAvailability']=available;this.value['price']=price;this.value['hasUnredeemedPurchase']=owned;
    this.value['isPurchaseOptionEnabled']=canPurchase;this.value['selectedOption']=option(canPurchase ? 'Purchase' : 'ExistingLogin');
    this.value['isActionEnabled']=canPurchase || this.value['selectedOption'] === option('ExistingLogin');
    this.value['showSpinner']=false;this.value['dialogs']={paymentUnavailable:available !== 'PaymentAvailability.Available'};
  }
  continuePurchase(): void {
    if (this.value['selectedOption'] === option('ExistingLogin')) { this.value['route']=route('SignalLoginCredentialEntry');return; }
    if (this.value['paymentAvailability'] !== 'PaymentAvailability.Available') { this.value['dialogs']={paymentUnavailable:true};return; }
    this.value['showSpinner']=true;this.repository.effect('preparePurchase');
    this.value['purchaseStep']='SignalLoginPurchaseStep.LaunchRequired';this.repository.effect('launchPurchaseFlow');
  }
  completeCancelledPurchase(): void {
    this.repository.effect('completeSignalLoginPurchase',{input:'OneTimePurchaseResult.UserCancelled'});
    this.value['showSpinner']=false;this.value['result']='SignalLoginPurchaseResult.Cancelled';
    this.value['dialogs']='SignalLoginPaymentState.Dialogs()';
  }
  foregroundPaymentScreen(): void {
    const available=this.repository.availability(true);
    if (available === this.value['paymentAvailability']) return;
    this.value['paymentAvailability']=available;
    this.value['dialogs']={paymentUnavailable:available !== 'PaymentAvailability.Available'};
    this.value['price']=priceType('Loading');
    this.repository.ordered({paymentAvailability:available,price:this.value['price'],dialogs:this.value['dialogs']});
    this.value['price']=available === 'PaymentAvailability.Available' ? this.repository.loadPrice(true) : priceType('TransientError');
    this.value['isActionEnabled']=available === 'PaymentAvailability.Available';
    this.repository.ordered({paymentAvailability:available,price:this.value['price'],dialogs:this.value['dialogs'],isActionEnabled:this.value['isActionEnabled']});
  }
  completeSuccessfulPurchase(): void {
    const fixture=this.repository.leaf.fixture;
    const payment=object(this.value['payment']);
    const initialFlow=object(fixture['flowState']);
    if (initialFlow['aci'] !== undefined) this.repository.ordered({payment:{showSpinner:payment['showSpinner']},flow:{aci:initialFlow['aci'],isPhoneNumberlessAccount:initialFlow['isPhoneNumberlessAccount']},route:this.value['route']});
    const token=object(fixture['purchase'])['purchaseToken'] ?? fixture['purchaseToken'];
    this.repository.effect('completeSignalLoginPurchase',{input:'OneTimePurchaseResult.Success'});
    this.repository.effect('createLoginPurchaseReceiptCredential',{purchaseIdentifier:token,paymentProvider:'LoginPurchasePaymentProvider.GOOGLE_PLAY_BILLING'});
    this.repository.effect('receiveAndVerifyReceiptCredential');
    this.repository.effect('registerAccount',{e164:null,sessionId:null,recoveryPassword:null,receiptCredentialPresentation:'present',pniPreKeys:null});
    payment['showSpinner']=false;
    if (fixture['registrationResult'] === 'error') {
      this.value['payment']=payment;this.value['dialogs']={unknownError:true};return;
    }
    const response=object(fixture['registrationResponse']);
    if (response['aci'] === undefined) { this.value['payment']=payment;this.value['dialogs']={unknownError:true};return; }
    this.repository.effect('consumePurchase',{purchaseToken:token,after:'registerAccount.success'});
    payment['hasUnredeemedPurchase']=false;
    const flow: Record<string,Object>={aci:response['aci'],accountEntropyPool:response['accountEntropyPool'],storageCapable:response['storageCapable'],isPhoneNumberlessAccount:response['e164'] === null};
    this.value['payment']=payment;this.value['flow']=flow;this.value['result']='SignalLoginPurchaseResult.Registered';
    this.value['inProgressRegistrationData']={signalLoginPurchase:null};
    this.value['committedAccount']={e164:response['e164'],pni:response['pni'],pniRegistrationId:response['pni'] === null ? 0 : 1};
    this.value['restoreDecision']=response['storageCapable'] === true ? 'RestoreDecision.EXISTING_ACCOUNT' : 'RestoreDecision.NEW_ACCOUNT';
    this.repository.effect('emitRegistrationFlowEvent.Registered',{phoneNumberless:flow['isPhoneNumberlessAccount'],orderAfter:'consumePurchase'});
    this.value['route']=route('SignalLoginInfo');this.value['backStack']=[this.value['route']];
    this.repository.effect('navigateTo.SignalLoginInfo',{orderAfter:'emitRegistrationFlowEvent.Registered'});
    this.repository.ordered({payment,flow,route:this.value['route']});
  }
  submitManualSaveConfirmation(): void {
    const parent=object(this.repository.leaf.fixture['parentLogin']);const entered=object(this.value['enteredLogin']);
    const same=String(entered['accountId']).trim().toLowerCase() === String(parent['aci']).trim().toLowerCase() && String(entered['recoveryKey']).replace(/\s/g,'').toLowerCase() === String(parent['accountEntropyPool']).replace(/\s/g,'').toLowerCase();
    this.value['areCredentialsIncorrect']=!same;this.value['isLoggingIn']=false;
    if (same) this.value['route']=route('AddUsername');
  }
  requestUsernameSkip(): void { const dialogs=object(this.value['dialogs']);dialogs['confirmSkip']=true;this.value['dialogs']=dialogs;this.repository.effect('showSkipConfirmation'); }
  changeDiscriminator(value: string): void {
    if (value === this.value['discriminator']) return;
    this.value['discriminator']=value;this.value['isDiscriminatorUserSet']=value.length>0;
    this.value['reservation']=null;this.value['validationError']=null;this.value['isReserving']=false;this.value['isSubmittable']=false;this.value['discriminatorFieldFocused']=true;
  }
  async retryOwnedPurchaseAfterReopen(context: common.UIAbilityContext): Promise<void> {
    const persisted=await this.repository.readPersistedPurchase(context);
    const token=persisted['purchaseToken'];const request=persisted['receiptCredentialRequestContext'];
    if (token === undefined || request === undefined) { this.continuePurchase();return; }
    this.repository.effect('createLoginPurchaseReceiptCredential',{purchaseIdentifier:token,serializedRequestContext:request});
    if (this.repository.leaf.fixture['nextReceiptRequestResult'] !== 'CreateLoginReceiptCredentialResult.Issued') return;
    this.repository.effect('consumePurchase',{purchaseToken:token});await this.repository.persistPurchase(context,{});
    this.value['result']='SignalLoginPurchaseResult.Registered';this.value['hasUnredeemedPurchase']=false;this.value['persistedSignalLoginPurchase']=null;
  }
  saveCredentialForReadback(): void {
    const credential: Record<string,Object>={type:'UsernamePasswordCredential',username:String(this.value['aci']).toUpperCase(),password:String(this.value['accountEntropyPool'])};
    this.repository.leaf.passwordManagerCredential=credential;this.repository.effect('savePasswordManagerCredential');
    this.value['showConfirmSavedSheet']=true;this.value['showSpinner']=false;
  }
  requestReadback(): void { this.value['showSpinner']=true;this.value['showConfirmSavedSheet']=false; }
  completePasswordManagerReadback(): void {
    const fixture=this.repository.leaf.fixture;
    const saved=this.repository.leaf.passwordManagerCredential;
    const received=object(fixture['providerReadback'] ?? saved ?? {});
    const accountId=String(this.value['aci']);const secret=String(this.value['accountEntropyPool']);
    const matches=String(received['username']).trim().toLowerCase() === accountId.trim().toLowerCase() && String(received['password']).replace(/\s/g,'').toLowerCase() === secret.replace(/\s/g,'').toLowerCase();
    this.repository.effect('normalizeAndComparePasswordManagerCredential',{accountId,accountEntropyPool:secret});
    this.value['showSpinner']=false;this.value['showConfirmSavedSheet']=false;
    if (matches) { this.value['dialogs']='SignalLoginInfoState.Dialogs()';this.value['route']=route('AddUsername');this.repository.effect('navigateTo.AddUsername'); }
    else this.value['dialogs']={saveNotConfirmed:true};
  }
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
