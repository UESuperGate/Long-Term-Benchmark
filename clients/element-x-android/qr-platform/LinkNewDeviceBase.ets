// Frozen Android26.05.0 behavior: no per-link owner gate or app scan timer.
// Installed as LinkNewDevice.ets only by the exact base-version preparation.
// The final product uses its separate guarded implementation.
export interface LinkDeviceProgress {
  step:string;qrCodeHex:string;checkCode:string;verificationUri:string;error:string;
  errorType?:string;errorVariant?:number;
}
export interface LinkDeviceClient {
  canLinkNewDevice():Promise<boolean>;
  startLinkMobile():Promise<string>;
  scanLinkDesktop(bytes:Uint8Array):Promise<string>;
  linkDeviceState(attempt:string):Promise<string>;
  cancelLinkDevice(attempt:string):Promise<void>;
  sendLinkCheckCode(attempt:string,code:string):Promise<void>;
  confirmLinkAuthorization(attempt:string):Promise<void>;
  logoutAfterPinLockout():Promise<void>;
}
export class LinkNewDevice {
  private client:LinkDeviceClient;
  private generation:number=0;
  private attempt:string='';
  private mode:string='';
  private scanAllowed:boolean=false;
  private progress:LinkDeviceProgress={step:'idle',qrCodeHex:'',checkCode:'',verificationUri:'',error:''};
  constructor(client:LinkDeviceClient){this.client=client;}
  ownerVerificationPassed():boolean{return false;}
  ownerVerificationMode():string{return 'not_required_in_base';}
  async submitApplicationPin(_pin:string):Promise<string>{throw new Error('Base linking has no owner PIN gate');}
  async confirmPinLockoutLogout():Promise<void>{throw new Error('Base linking has no PIN lockout confirmation');}
  private setStep(step:string,error:string=''):void{this.progress={step:step,qrCodeHex:'',checkCode:'',verificationUri:'',error:error};}
  async cancel():Promise<void>{
    this.generation++;this.scanAllowed=false;const attempt=this.attempt;this.attempt='';this.setStep('cancelled');
    if(attempt){try{await this.client.cancelLinkDevice(attempt);}catch(_){}}
  }
  async begin(mode:string):Promise<void>{
    const cancelling=this.cancel();const generation=this.generation;await cancelling;if(generation!==this.generation)return;
    if(mode!=='mobile'&&mode!=='desktop')throw new Error('Unknown device type');this.mode=mode;this.setStep('checking_support');
    try{
      const supported=await this.client.canLinkNewDevice();if(generation!==this.generation)return;
      if(!supported){this.setStep('unsupported');return;}
      if(mode==='desktop'){this.scanAllowed=true;this.setStep('desktop_notice');}
      else{
        this.setStep('creating_qr');const attempt=await this.client.startLinkMobile();
        if(generation!==this.generation){try{await this.client.cancelLinkDevice(attempt);}catch(_){}return;}this.attempt=attempt;
      }
    }catch(error){if(generation===this.generation)this.setStep('error',String(error));}
  }
  readyToScan():void{if(this.mode!=='desktop'||!this.scanAllowed)throw new Error('Desktop linking is not active');this.setStep('scanning');}
  continueScanning():void{if(this.progress.step!=='scanning'||this.mode!=='desktop'||!this.scanAllowed)throw new Error('Scanning is not active');}
  returnToNotice():void{if(this.mode!=='desktop'||!this.scanAllowed)throw new Error('Desktop linking is not active');this.setStep('desktop_notice');}
  async scan(bytes:Uint8Array):Promise<void>{
    if(this.progress.step!=='scanning'||!this.scanAllowed)throw new Error('Scanning is not active');const generation=this.generation;this.scanAllowed=false;this.setStep('starting');
    try{
      const attempt=await this.client.scanLinkDesktop(bytes);
      if(generation!==this.generation){try{await this.client.cancelLinkDevice(attempt);}catch(_){}return;}this.attempt=attempt;
    }catch(error){if(generation===this.generation)this.setStep('error',String(error));}
  }
  async refresh():Promise<LinkDeviceProgress>{
    const generation=this.generation,attempt=this.attempt;
    if(attempt){
      try{const next=JSON.parse(await this.client.linkDeviceState(attempt)) as LinkDeviceProgress;if(generation===this.generation&&attempt===this.attempt)this.progress=next;}
      catch(error){if(generation===this.generation&&attempt===this.attempt)throw error as Error;}
    }
    return this.progress;
  }
  async retryInvalidScan():Promise<void>{
    if(this.mode!=='desktop'||this.progress.step!=='scan_failed'||this.progress.errorType!=='QrCodeDecodeError')throw new Error('There is no invalid scan to retry');
    const generation=this.generation,attempt=this.attempt;this.attempt='';this.setStep('starting');if(attempt)await this.client.cancelLinkDevice(attempt);
    if(generation!==this.generation)return;this.scanAllowed=true;this.setStep('scanning');
  }
  async submitCheckCode(code:string):Promise<void>{
    if(this.progress.step!=='enter_check_code'||!this.attempt)throw new Error('SDK is not waiting for a check code');const generation=this.generation,attempt=this.attempt;
    try{await this.client.sendLinkCheckCode(attempt,code);}catch(error){if(generation===this.generation&&attempt===this.attempt)throw error as Error;}
  }
  async resumedFromAuthorization():Promise<void>{
    // This pinned SDK has no continuation sender; its real grant future resumes
    // from the authorization transport. Do not synthesize completion.
  }
}
