import { OwnerVerification } from './OwnerVerification';
import systemDateTime from '@ohos.systemDateTime';

export interface LinkDeviceProgress {
  step: string;
  qrCodeHex: string;
  checkCode: string;
  verificationUri: string;
  error: string;
  errorType?: string;
  errorVariant?: number;
}

// The product MatrixClient and the native protocol component use the same flow.
// Owner verification is not injectable; it follows the real platform/Asset policy.
export interface LinkDeviceClient {
  canLinkNewDevice(): Promise<boolean>;
  startLinkMobile(): Promise<string>;
  scanLinkDesktop(bytes: Uint8Array): Promise<string>;
  linkDeviceState(attempt: string): Promise<string>;
  cancelLinkDevice(attempt: string): Promise<void>;
  sendLinkCheckCode(attempt: string, code: string): Promise<void>;
  confirmLinkAuthorization(attempt: string): Promise<void>;
  logoutAfterPinLockout(): Promise<void>;
}

// Final-version flow; base behavior must use its own version binding.
export class LinkNewDevice {
  private owner: OwnerVerification = new OwnerVerification();
  private generation: number = 0;
  private attempt: string = '';
  private authorizationSendingAttempt: string = '';
  private authorizationConfirmedAttempt: string = '';
  private mode: string = '';
  private ownerVerified: boolean = false;
  private ownerMode: string = 'none';
  private timer: number = -1;
  private desktopDeadline: number = 0;
  private scanAllowed: boolean = false;
  private progress: LinkDeviceProgress = { step: 'idle', qrCodeHex: '', checkCode: '', verificationUri: '', error: '' };
  private client: LinkDeviceClient;
  constructor(client: LinkDeviceClient) { this.client = client; }

  static createFallbackTestQrBytes(label: string = 'matrix:link:emulator'): Uint8Array {
    const out = new Uint8Array(label.length);
    for (let i = 0; i < label.length; i++) {
      out[i] = label.charCodeAt(i) & 0xff;
    }
    return out;
  }

  ownerVerificationPassed(): boolean { return this.ownerVerified; }
  ownerVerificationMode(): string { return this.ownerMode; }
  async submitApplicationPin(pin:string):Promise<string> { return await this.owner.submitApplicationPin(pin); }

  private setStep(step: string, error: string = ''): void {
    this.progress = { step: step, qrCodeHex: '', checkCode: '', verificationUri: '', error: error };
  }

  private clearTimer(): void {
    if (this.timer !== -1) clearTimeout(this.timer);
    this.timer = -1;
    this.desktopDeadline = 0;
  }

  async cancel(): Promise<void> {
    this.generation++;
    this.clearTimer();
    this.ownerVerified = false;
    this.ownerMode = 'none';
    this.scanAllowed = false;
    try { this.owner.cancel(); } catch (_) {}
    const attempt = this.attempt;
    this.attempt = '';
    this.authorizationSendingAttempt='';this.authorizationConfirmedAttempt='';
    this.setStep('cancelled');
    if (attempt) {
      try { await this.client.cancelLinkDevice(attempt); } catch (_) {}
    }
  }

  private startDesktopTimer(): void {
    this.clearTimer();
    const generation = this.generation;
    this.desktopDeadline = this.elapsedTime() + 120000;
    this.timer = setTimeout(() => {
      if (generation !== this.generation) return;
      try { this.expireDesktopIfElapsed(); }
      catch (_) { this.clearTimer();this.ownerVerified=false;this.scanAllowed=false;this.setStep('error','Unable to determine elapsed scan time'); }
    }, 120000);
  }

  private elapsedTime():number {
    const value=systemDateTime.getUptime(systemDateTime.TimeType.ACTIVE,false);
    if(!Number.isFinite(value)||value<0)throw new Error('Invalid elapsed time');
    return value;
  }

  private expireDesktopIfElapsed():void {
    if(this.desktopDeadline>0&&this.elapsedTime()>=this.desktopDeadline){
      this.clearTimer();this.ownerVerified=false;this.scanAllowed=false;
      this.setStep('expired','Scanning QR code took too long');
    }
  }

  async begin(mode: string): Promise<void> {
    const cancelling = this.cancel();
    const generation = this.generation;
    await cancelling;
    if (generation !== this.generation) return;
    if (mode !== 'mobile' && mode !== 'desktop') throw new Error('Unknown device type');
    this.mode = mode;
    this.setStep('checking_support');
    try {
      const supported = await this.client.canLinkNewDevice();
      if (generation !== this.generation) return;
      if (!supported) { this.setStep('unsupported'); return; }
      this.setStep('owner_verification');
      const verification = await this.owner.verify();
      if (generation !== this.generation) return;
      this.ownerVerified = true;
      this.ownerMode = verification.mode;
      if (mode === 'desktop') {
        this.scanAllowed = true;
        this.startDesktopTimer();
        this.setStep('desktop_notice');
      } else {
        this.setStep('creating_qr');
        const attempt = await this.client.startLinkMobile();
        if (generation !== this.generation) {
          try { await this.client.cancelLinkDevice(attempt); } catch (_) {}
          return;
        }
        this.attempt = attempt;
      }
    } catch (error) {
      if (generation === this.generation) {
        this.ownerVerified = false;
        this.ownerMode = 'failed';
        if((error as Error).message==='APPLICATION_PIN_LOCKED_OUT') {
          this.setStep('pin_locked_out','Sign out to reset the application PIN');return;
        }
        this.setStep('error', String(error));
      }
    }
  }

  async confirmPinLockoutLogout():Promise<void> {
    // The pinned Android presenter shows a sign-out prompt at zero attempts;
    // only its explicit SignOut event invokes the actual logout use case.
    const requestedGeneration=this.generation;
    if(this.progress.step!=='pin_locked_out'||!await this.owner.isPinLockedOut())throw new Error('No locked PIN sign-out confirmation is pending');
    if(requestedGeneration!==this.generation)return;
    const cancelling=this.cancel();const generation=this.generation;await cancelling;
    try { await this.client.logoutAfterPinLockout();if(generation===this.generation)this.setStep('signed_out'); }
    catch(error) { if(generation===this.generation)this.setStep('error','Sign-out requires attention');throw error as Error; }
  }

  readyToScan(): void {
    this.expireDesktopIfElapsed();
    if (this.mode !== 'desktop' || !this.ownerVerified || !this.scanAllowed) throw new Error('Unlock to scan a QR code');
    this.startDesktopTimer();
    this.setStep('scanning');
  }

  continueScanning(): void {
    // Foreground resume must not reset the original two-minute deadline.
    this.expireDesktopIfElapsed();
    if(this.progress.step!=='scanning'||this.mode!=='desktop'||!this.ownerVerified||!this.scanAllowed)throw new Error('This scan attempt is no longer active');
  }

  returnToNotice(): void {
    this.expireDesktopIfElapsed();
    if (!this.ownerVerified || !this.scanAllowed) throw new Error('Unlock to link a device');
    this.startDesktopTimer();
    this.setStep('desktop_notice');
  }

  async scan(bytes: Uint8Array): Promise<void> {
    this.expireDesktopIfElapsed();
    if (this.progress.step !== 'scanning' || !this.ownerVerified || !this.scanAllowed) throw new Error('Unlock to scan a QR code');
    const generation = this.generation;
    this.scanAllowed = false;
    this.clearTimer();
    this.setStep('starting');
    try {
      const attempt = await this.client.scanLinkDesktop(bytes);
      if (generation !== this.generation) {
        try { await this.client.cancelLinkDevice(attempt); } catch (_) {}
        return;
      }
      this.attempt = attempt;
    } catch (error) {
      if (generation === this.generation) this.setStep('error', String(error));
    }
  }

  async retryInvalidScan():Promise<void> {
    if(this.mode!=='desktop'||!this.ownerVerified||this.progress.step!=='scan_failed'||this.progress.errorType!=='QrCodeDecodeError')throw new Error('There is no invalid scan to retry');
    const generation=this.generation,attempt=this.attempt;this.attempt='';this.setStep('starting');
    if(attempt)await this.client.cancelLinkDevice(attempt);
    if(generation!==this.generation)return;
    // Frozen Android onScannedCode cancels its timer before parsing. Its
    // scanner TryAgain only restores scanning, without rearming that timer.
    this.scanAllowed=true;this.setStep('scanning');
  }

  async refresh(): Promise<LinkDeviceProgress> {
    this.expireDesktopIfElapsed();
    if(this.owner.requiresApplicationPin())this.setStep('application_pin');
    const generation = this.generation;
    const attempt = this.attempt;
    if (attempt) {
      try {
        const progress = JSON.parse(await this.client.linkDeviceState(attempt)) as LinkDeviceProgress;
        if (generation === this.generation && attempt === this.attempt) this.progress = progress;
      }catch(error){if(generation===this.generation&&attempt===this.attempt)throw error as Error;}
    }
    return this.progress;
  }

  async submitCheckCode(code: string): Promise<void> {
    if (this.progress.step !== 'enter_check_code' || !this.attempt) throw new Error('SDK is not waiting for a check code');
    const generation=this.generation,attempt=this.attempt;
    try{await this.client.sendLinkCheckCode(attempt,code);}catch(error){if(generation===this.generation&&attempt===this.attempt)throw error as Error;}
  }

  async resumedFromAuthorization(): Promise<void> {
    if (this.progress.step === 'waiting_for_auth' && this.attempt){
      const generation=this.generation,attempt=this.attempt;
      if(this.authorizationSendingAttempt===attempt||this.authorizationConfirmedAttempt===attempt)return;
      this.authorizationSendingAttempt=attempt;
      try{await this.client.confirmLinkAuthorization(attempt);if(generation===this.generation&&attempt===this.attempt)this.authorizationConfirmedAttempt=attempt;}
      catch(error){if(generation===this.generation&&attempt===this.attempt)throw error as Error;}
      finally{if(this.authorizationSendingAttempt===attempt)this.authorizationSendingAttempt='';}
    }
  }
}
