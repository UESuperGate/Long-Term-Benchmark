import { isLoopbackBrowserAddress } from './HomeserverAddress';
import common from '@ohos.app.ability.common';
import ApplicationStateChangeCallback from '@ohos.app.ability.ApplicationStateChangeCallback';
import image from '@ohos.multimedia.image';
import { MatrixClient } from './MatrixClient';
import { LinkNewDevice, LinkDeviceProgress } from './LinkNewDevice';
import { DeviceQrCode } from './DeviceQrCode';
import { DeviceQrCamera } from './DeviceQrCamera';

// Included only in the pinned modern product with the real binary image codec.
// The flow and SDK own authentication, deadlines, attempts and cryptography.
@Component
export struct LinkDevicePanel {
  client: MatrixClient = new MatrixClient();
  onClose: () => void = (): void => {};
  onSignedOut: () => void = (): void => {};
  @State progress: LinkDeviceProgress = { step:'idle',qrCodeHex:'',checkCode:'',verificationUri:'',error:'' };
  @State support: string = 'loading';
  @State mode: string = '';
  @State pin: string = '';
  @State digits: string = '';
  @State message: string = '';
  @State qr: image.PixelMap | undefined = undefined;
  @State cameraOpen: boolean = false;
  private flow?: LinkNewDevice;
  private scanner: DeviceQrCamera = new DeviceQrCamera();
  private surface: XComponentController = new XComponentController();
  private timer: number = -1;
  private active: boolean = false;
  private refreshing: boolean = false;
  private qrValue: string = '';
  private authorizationOpened: boolean = false;
  private generation: number = 0;
  private callbacks: ApplicationStateChangeCallback = {
    onApplicationForeground: (): void => { this.resumed(); },
    onApplicationBackground: (): void => { this.pauseCamera(false); }
  };

  aboutToAppear(): void {
    this.active=true;this.flow=new LinkNewDevice(this.client);this.checkSupport();
    this.timer=setInterval(() => this.refresh(),400);
    (getContext(this) as common.UIAbilityContext).getApplicationContext().on('applicationStateChange',this.callbacks);
  }
  aboutToDisappear(): void {
    this.active=false;this.generation++;
    if(this.timer!==-1)clearInterval(this.timer);this.timer=-1;
    (getContext(this) as common.UIAbilityContext).getApplicationContext().off('applicationStateChange',this.callbacks);
    this.scanner.close();if(this.flow)this.flow.cancel();this.releaseQr();this.pin='';this.digits='';
  }
  private releaseQr(): void { if(this.qr)this.qr.release();this.qr=undefined;this.qrValue=''; }
  private async checkSupport(): Promise<void> {
    this.support='loading';const generation=this.generation;
    try { const supported=await this.client.canLinkNewDevice();if(this.active&&generation===this.generation)this.support=supported?'supported':'unsupported'; }
    catch(_) { if(this.active&&generation===this.generation)this.support='error'; }
  }
  private async begin(mode: string): Promise<void> {
    this.generation++;const generation=this.generation;this.mode=mode;this.authorizationOpened=false;this.message='';this.pin='';this.digits='';this.releaseQr();
    await this.scanner.close();if(!this.active||generation!==this.generation)return;this.cameraOpen=false;
    try { if(!this.flow)throw new Error('Flow is unavailable');await this.flow.begin(mode);await this.refresh(); }
    catch(_) { if(this.active&&generation===this.generation)this.message='Unable to start linking. Please try again.'; }
  }
  private async refresh(): Promise<void> {
    if(!this.active||this.refreshing||!this.flow)return;this.refreshing=true;
    const generation=this.generation;
    try {
      const next=await this.flow.refresh();if(!this.active||generation!==this.generation)return;
      this.progress=next;
      if(next.step!=='scanning'&&this.cameraOpen){this.cameraOpen=false;await this.scanner.close();}
      if(next.step==='waiting_for_auth'&&!this.authorizationOpened){this.authorizationOpened=true;await this.authorize();if(!this.active||generation!==this.generation)return;}
      if(next.step==='qr_ready'&&next.qrCodeHex!==this.qrValue){
        const hex=next.qrCodeHex;if(!/^(?:[a-f0-9]{2})+$/.test(hex)||hex.length>8192)throw new Error('Invalid SDK QR data');
        const bytes=new Uint8Array(hex.length/2);for(let index=0;index<bytes.length;index++)bytes[index]=parseInt(hex.slice(index*2,index*2+2),16);
        let rendered: image.PixelMap | undefined = undefined;
        try { rendered=await DeviceQrCode.render(bytes,864); }
        finally { bytes.fill(0); }
        if(!this.active||generation!==this.generation){if(rendered)rendered.release();return;}
        this.releaseQr();this.qr=rendered;this.qrValue=hex;
      }else if(next.step!=='qr_ready'){this.releaseQr();}
    }catch(_) { if(this.active&&generation===this.generation)this.message='Unable to update linking. Please try again.'; }
    finally { this.refreshing=false; }
  }
  private async submitPin(): Promise<void> {
    const pin=this.pin;this.pin='';const generation=this.generation;
    try { if(this.flow){const result=await this.flow.submitApplicationPin(pin);if(this.active&&generation===this.generation)this.message=result==='wrong'?'Incorrect PIN. Please try again.':'';} }
    catch(_) { if(this.active&&generation===this.generation)this.message='Unable to verify this PIN.'; }
  }
  private async submitDigits(): Promise<void> {
    const digits=this.digits;this.digits='';const generation=this.generation;
    try { if(this.flow)await this.flow.submitCheckCode(digits); }
    catch(_) { if(this.active&&generation===this.generation)this.message='The code could not be confirmed. Please try again.'; }
  }
  private openScanner(): void {
    try { if(!this.flow)throw new Error('Flow is unavailable');if(this.progress.step==='scanning')this.flow.continueScanning();else this.flow.readyToScan();this.cameraOpen=true;this.message=''; }
    catch(_) { this.message='This linking attempt has expired. Please try again.'; }
  }
  private async startCamera(): Promise<void> {
    const generation=this.generation;
    try {
      await this.scanner.start(getContext(this) as common.UIAbilityContext,this.surface.getXComponentSurfaceId(),async(bytes:Uint8Array) => {
        if(!this.active||generation!==this.generation)return;
        try { if(this.flow)await this.flow.scan(bytes); }
        finally { this.cameraOpen=false;await this.scanner.close(); }
      },(_message:string) => { if(this.active&&generation===this.generation)this.message='Camera access is unavailable. Check the camera permission and try again.'; });
    }catch(_) { if(this.active&&generation===this.generation){this.cameraOpen=false;this.message='Unable to open the camera.';} }
  }
  private async pauseCamera(returnToNotice: boolean = true): Promise<void> {
    if(this.cameraOpen){this.cameraOpen=false;await this.scanner.close();}
    try { if(returnToNotice&&this.flow)this.flow.returnToNotice(); }catch(_) {}
  }
  private async authorize(): Promise<void> {
    const uri=this.progress.verificationUri;
    if(!uri.startsWith('https://')&&!isLoopbackBrowserAddress(uri)){this.message='The authorization address is unavailable.';return;}
    try { await (getContext(this) as common.UIAbilityContext).startAbility({action:'ohos.want.action.viewData',uri:uri}); }
    catch(_) { this.message='Unable to open the authorization page.'; }
  }
  private async resumed(): Promise<void> {
    const generation=this.generation;
    try { if(this.active&&this.flow)await this.flow.resumedFromAuthorization(); }
    catch(_) { if(this.active&&generation===this.generation)this.message='Authorization could not be completed. Please try again.'; }
  }
  private errorText(): string {
    if(this.progress.step==='expired'||['Expired','NotFound','DeviceNotFound'].includes(this.progress.errorType||''))return 'This linking attempt has expired.';
    if(this.progress.errorType==='InvalidCheckCode')return 'The two digit codes do not match.';
    if(['UnsupportedProtocol','UnsupportedQrCodeType'].includes(this.progress.errorType||''))return 'This QR code is not supported.';
    if(this.progress.errorType==='ConnectionInsecure')return 'A secure connection could not be established.';
    if(this.progress.errorType==='OtherDeviceAlreadySignedIn')return 'The other device is already signed in.';
    if(this.progress.errorType==='Cancelled')return 'Linking was cancelled.';
    return 'Unable to link this device.';
  }
  private async close(): Promise<void> {
    this.generation++;this.cameraOpen=false;await this.scanner.close();if(this.flow)await this.flow.cancel();this.releaseQr();this.onClose();
  }
  private async retryAfterError():Promise<void> {
    const generation=++this.generation;this.cameraOpen=false;this.authorizationOpened=false;this.mode='';this.pin='';this.digits='';this.message='';this.releaseQr();
    try {
      await this.scanner.close();if(this.flow)await this.flow.cancel();
      if(!this.active||generation!==this.generation)return;
      if(this.flow)this.progress=await this.flow.refresh();
      // Frozen Error.onRetry resets the handlers and returns to Root's device
      // choice. It does not silently begin another desktop attempt.
    }catch(_){if(this.active&&generation===this.generation)this.message='Unable to reset linking. Please try again.';}
  }

  build() {
    Column({space:16}) {
      Text('Link a new device').id('link-device-title').fontSize(26)
      if(this.support==='loading'){LoadingProgress();Text('Checking device linking…')}
      else if(this.support==='unsupported'||this.progress.step==='unsupported'){Text('Device linking is unavailable for this account.').id('link-device-unsupported')}
      else if(this.support==='error'){Text('Unable to check device linking.');Button('Try again').id('link-device-support-retry').onClick(()=>this.checkSupport())}
      else if(this.progress.step==='idle'||this.progress.step==='cancelled'){
        Button('Link a mobile device').id('link-device-mobile').onClick(()=>this.begin('mobile'))
        Button('Link a desktop device').id('link-device-desktop').onClick(()=>this.begin('desktop'))
      }else if(this.progress.step==='application_pin'){
        Text('Enter your application PIN').id('link-device-owner-pin-title')
        TextInput({text:this.pin,placeholder:'PIN'}).id('link-device-owner-pin').type(InputType.Password).maxLength(4).onChange((value:string)=>this.pin=value)
        Button('Unlock').id('link-device-owner-unlock').onClick(()=>this.submitPin())
      }else if(this.progress.step==='pin_locked_out'){
        Text('No PIN attempts remain. Sign out to reset your PIN.').id('link-device-pin-locked')
        Button('Sign out').id('link-device-pin-signout').onClick(async()=>{try{if(!this.flow)throw new Error('No active flow');await this.flow.confirmPinLockoutLogout();this.onSignedOut();}catch(_){this.message='Unable to sign out. Please try again.';}})
      }else if(this.progress.step==='desktop_notice'){
        Text('Open Element on your desktop, choose to sign in with a QR code, then scan that code here.').id('link-device-desktop-notice')
        Text('Only scan a QR code after following the steps above on your own device. Never scan a code sent by another person.').id('link-device-desktop-warning').fontSize(14).fontColor('#b3261e').padding(12).backgroundColor('#fce8e6').borderRadius(12)
        Button('Scan QR code').id('link-device-scan-open').onClick(()=>this.openScanner())
      }else if(this.progress.step==='scanning'){
        if(!this.cameraOpen){Button('Continue scanning').id('link-device-scan-resume').onClick(()=>this.openScanner())}
        if(this.cameraOpen){XComponent({id:'link-device-camera',type:'surface',controller:this.surface}).width('100%').height(300).onLoad(()=>this.startCamera())}
        Button('Back').id('link-device-scan-back').onClick(()=>this.pauseCamera())
      }else if(this.progress.step==='qr_ready'){
        Text('Scan this code with your new device.').id('link-device-qr-instructions')
        if(this.qr){Image(this.qr).width(280).height(280).objectFit(ImageFit.Contain).id('link-device-qr-image')}
      }else if(this.progress.step==='enter_check_code'){
        Text('Enter the two digits shown on your new device.')
        TextInput({text:this.digits,placeholder:'Two digit code'}).id('link-device-digits').maxLength(2).onChange((value:string)=>this.digits=value)
        Button('Confirm').id('link-device-digits-confirm').onClick(()=>this.submitDigits())
      }else if(this.progress.step==='confirm_check_code'){
        Text('Check that these digits match the other device.')
        Text(this.progress.checkCode).id('link-device-compare-digits').fontSize(38)
      }else if(this.progress.step==='waiting_for_auth'){
        Text('Authorize the new device to continue.')
        Button('Continue in browser').id('link-device-authorize').onClick(()=>this.authorize())
        Button('I have authorized this device').id('link-device-authorized').onClick(()=>this.resumed())
      }else if(this.progress.step==='done'){
        Text('Your new device is linked.').id('link-device-complete')
        Button('Done').id('link-device-done').onClick(()=>this.close())
      }else if(this.progress.step==='scan_failed'){
        Text('This QR code could not be recognized. Try scanning it again.').id('link-device-scan-failure')
        Button('Try again').id('link-device-scan-retry').onClick(async()=>{try{if(this.flow)await this.flow.retryInvalidScan();await this.refresh();this.openScanner();}catch(_){this.message='Unable to resume scanning. Please try again.';}})
      }else if(this.progress.step==='expired'||this.progress.step==='error'){
        Text(this.errorText()).id('link-device-error')
        Button('Try again').id('link-device-retry').onClick(()=>this.retryAfterError())
      }else{LoadingProgress();Text('Linking your device…').id('link-device-loading')}
      if(this.message){Text(this.message).id('link-device-message')}
      Button('Cancel').id('link-device-cancel').onClick(()=>this.close())
    }.padding(20).width('100%')
  }
}
