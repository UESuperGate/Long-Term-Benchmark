import userAuth from '@ohos.userIAM.userAuth';
import crypto from '@ohos.security.cryptoFramework';
import { BusinessError } from '@ohos.base';
import { ProtectedPin, ProtectedPinResult } from './ProtectedPin';

export interface OwnerUnlockAvailability { pin:number; face:number; fingerprint:number; }
export interface OwnerUnlockResult { mode:string; authenticationPerformed:boolean; }

// Pinned Android DeviceUnlockPresenter policy: system credential, protected app
// PIN, or immediate release only when both configurations are reliably absent.
export class OwnerVerification {
  private active?: userAuth.UserAuthInstance;
  private generation: number = 0;
  private rejectPending?: (error: Error) => void;
  private resolvePin?: (result:OwnerUnlockResult) => void;
  private awaitingPin: boolean = false;
  private pin: ProtectedPin = new ProtectedPin();

  private static credentialStatus(type:userAuth.UserAuthType):number {
    try { userAuth.getAvailableStatus(type,userAuth.AuthTrustLevel.ATL1);return 0; }
    catch(error) { return (error as BusinessError).code; }
  }
  static availability():OwnerUnlockAvailability {
    return { pin:OwnerVerification.credentialStatus(userAuth.UserAuthType.PIN), face:OwnerVerification.credentialStatus(userAuth.UserAuthType.FACE), fingerprint:OwnerVerification.credentialStatus(userAuth.UserAuthType.FINGERPRINT) };
  }
  requiresApplicationPin():boolean { return this.awaitingPin; }
  async isPinLockedOut():Promise<boolean> { return await this.pin.hasConfigured() && await this.pin.attemptsRemaining()===0; }

  cancel():void {
    this.generation++;
    const active=this.active;this.active=undefined;
    const reject=this.rejectPending;this.rejectPending=undefined;this.resolvePin=undefined;this.awaitingPin=false;
    try { if(active)active.cancel(); }
    finally { if(reject)reject(new Error('Owner verification cancelled')); }
  }

  async submitApplicationPin(value:string):Promise<ProtectedPinResult> {
    if(!this.awaitingPin||!this.resolvePin)throw new Error('No application PIN challenge is active');
    const generation=this.generation;const result=await this.pin.verify(value);
    if(generation!==this.generation)throw new Error('Owner verification cancelled');
    if(result==='correct'){
      const resolve=this.resolvePin;this.resolvePin=undefined;this.rejectPending=undefined;this.awaitingPin=false;
      resolve({mode:'application_pin',authenticationPerformed:true});
    }else if(result==='locked_out'){
      const reject=this.rejectPending;this.resolvePin=undefined;this.rejectPending=undefined;this.awaitingPin=false;
      if(reject)reject(new Error('APPLICATION_PIN_LOCKED_OUT'));
    }
    return result;
  }

  async verify():Promise<OwnerUnlockResult> {
    this.cancel();const attempt=this.generation;
    const availability=OwnerVerification.availability();
    const statuses=[availability.pin,availability.face,availability.fingerprint];
    const types:userAuth.UserAuthType[]=[];
    const authTypes=[userAuth.UserAuthType.PIN,userAuth.UserAuthType.FACE,userAuth.UserAuthType.FINGERPRINT];
    for(let index=0;index<statuses.length;index++)if(statuses[index]===0)types.push(authTypes[index]);
    if(types.length===0){
      // Only explicit NOT_SUPPORTED / NOT_ENROLLED results permit fallback.
      if(statuses.some((value:number)=>value!==12500005&&value!==12500010))throw new Error('System credential configuration could not be determined');
      const configured=await this.pin.hasConfigured();
      if(attempt!==this.generation)throw new Error('Owner verification cancelled');
      if(!configured)return {mode:'no_security_configured',authenticationPerformed:false};
      if(await this.pin.attemptsRemaining()===0)throw new Error('APPLICATION_PIN_LOCKED_OUT');
      if(attempt!==this.generation)throw new Error('Owner verification cancelled');
      this.awaitingPin=true;
      return new Promise<OwnerUnlockResult>((resolve,reject)=>{this.resolvePin=resolve;this.rejectPending=reject;});
    }
    const challenge=(await crypto.createRandom().generateRandom(32)).data;
    if(attempt!==this.generation){challenge.fill(0);throw new Error('Owner verification cancelled');}
    const instance=userAuth.getUserAuthInstance({challenge:challenge,authType:types,authTrustLevel:userAuth.AuthTrustLevel.ATL1},{title:'Unlock to link a device'});this.active=instance;
    return new Promise<OwnerUnlockResult>((resolve,reject)=>{
      this.rejectPending=reject;
      instance.on('result',{onResult:(result:userAuth.UserAuthResult):void=>{
        if(attempt!==this.generation)return;
        this.active=undefined;this.rejectPending=undefined;challenge.fill(0);
        if(result.result===userAuth.UserAuthResultCode.SUCCESS)resolve({mode:'system',authenticationPerformed:true});
        else reject(new Error('System owner verification failed: '+result.result));
      }});
      try{instance.start();}catch(error){this.active=undefined;this.rejectPending=undefined;challenge.fill(0);reject(error as Error);}
    });
  }
}
