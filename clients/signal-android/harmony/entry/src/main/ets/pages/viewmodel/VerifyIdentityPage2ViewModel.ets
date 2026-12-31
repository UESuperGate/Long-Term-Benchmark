import {
  AutoVerifyState,
  SafetyNumberParams,
  SafetyNumberRepository,
} from '../../security/SafetyNumberRepository';

@ObservedV2
export class VerifyIdentityPage2ViewModel {
  @Trace groupedDigits: string = '';
  @Trace verified: boolean = false;
  @Trace autoState: AutoVerifyState = 'UNAVAILABLE_PERMANENT';
  @Trace scanResult: string = '';
  private recipientId: string = '';
  private fingerprintDigits: string = '';

  async init(params: SafetyNumberParams | undefined): Promise<void> {
    this.recipientId = params?.recipientId ?? '';
    this.verified = params?.verifiedState === true;
    const remote = params?.recipientIdentity ?? this.recipientId;
    const digits = await SafetyNumberRepository.generateNumericFingerprint('local_identity', remote);
    if (digits !== undefined) {
      this.fingerprintDigits = digits;
      this.groupedDigits = SafetyNumberRepository.formatGrouped(digits);
    }
    this.autoState = await SafetyNumberRepository.autoVerify(this.recipientId);
  }

  toggleVerified(): void {
    this.verified = !this.verified;
    SafetyNumberRepository.setVerified(this.recipientId, this.verified);
  }

  async runAutoVerify(): Promise<void> {
    this.autoState = await SafetyNumberRepository.autoVerify(this.recipientId);
    if (this.autoState === 'VERIFIED') {
      this.verified = true;
    }
  }

  async applyScannedCode(scanned: string): Promise<void> {
    if (this.fingerprintDigits.length === 0) {
      this.scanResult = 'mismatch';
      return;
    }
    this.scanResult = SafetyNumberRepository.compareQr(this.fingerprintDigits, scanned) ? 'match' : 'mismatch';
    if (this.scanResult === 'match') {
      this.verified = true;
      SafetyNumberRepository.setVerified(this.recipientId, true);
    }
  }
}