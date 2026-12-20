/**
 * Version-gated Cross-User SAS Verification & Identity-Change Warning module (`13_user_verification`).
 */

export class UserVerificationStore {
  private readonly finalEnabled: boolean;
  private given: Record<string, any>;
  private state: Record<string, any>;

  constructor(finalEnabled: boolean, given: Record<string, any> = {}) {
    this.finalEnabled = finalEnabled;
    this.given = { ...given };
    this.state = {
      route: '',
      step: given.step || 'initial',
      request: given.request ? { ...given.request } : null,
      targetUserId: given.targetUserId || given.profileUserId || given.userId || null,
      userId: given.targetUserId || given.userId || given.profileUserId || null,
      sas: Array.isArray(given.sas) ? [...given.sas] : [],
      replyState: 'uninitialized',
      requestCalls: 0,
      startCalls: 0,
      approveCalls: Number(given.approveCalls || 0),
      declineCalls: Number(given.declineCalls || 0),
      cancelCalls: 0,
      cancelPending: false,
      identityState: given.identityState || 'unverified',
      warningVisible: given.identityState === 'verification_violation',
      profileBadge: null as string | null,
      timelineWarning: false,
      roomMemberWarning: false,
      verifyActionVisible: given.identityState !== 'verification_violation',
      withdrawVerificationActionVisible: given.identityState === 'verification_violation',
      profileWarningVisible: false,
      effect: null as string | null,
    };
  }

  private assertFinal(): void {
    if (!this.finalEnabled) {
      throw new Error('Cross-user verification is absent in baseline Element X');
    }
  }

  private snapshot(): Record<string, any> {
    return JSON.parse(JSON.stringify(this.state));
  }

  dispatch(event: { name: string; [key: string]: unknown }): Record<string, any> {
    this.assertFinal();
    this.state.effect = null;

    switch (event.name) {
      case 'verify_user_from_profile': {
        this.state.route = 'verify_user';
        this.state.request = {
          type: 'user',
          userId: this.given.profileUserId,
        };
        break;
      }

      case 'request_verification': {
        this.state.step = 'awaiting_other_device_response';
        this.state.effect = 'request_user_verification';
        this.state.requestCalls += 1;
        break;
      }

      case 'start_sas_verification': {
        this.state.step = 'awaiting_other_device_response';
        this.state.effect = 'start_verification';
        this.state.startCalls += 1;
        break;
      }

      case 'receive_challenge': {
        this.state.step = 'verifying';
        this.state.replyState = 'uninitialized';
        break;
      }

      case 'accept_challenge': {
        this.state.step = 'verifying';
        this.state.replyState = 'loading';
        this.state.effect = 'approve_verification';
        this.state.approveCalls += 1;
        break;
      }

      case 'decline_challenge': {
        this.state.step = 'verifying';
        this.state.replyState = 'loading';
        this.state.effect = 'decline_verification';
        this.state.declineCalls += 1;
        break;
      }

      case 'verification_finished': {
        this.state.step = 'completed';
        this.state.identityState = 'verified';
        this.state.warningVisible = false;
        break;
      }

      case 'cancel': {
        this.state.step = 'canceled';
        this.state.effect = 'cancel_verification';
        this.state.cancelCalls += 1;
        break;
      }

      case 'reset': {
        this.state.step = 'initial';
        this.state.effect = 'reset_verification';
        this.state.cancelPending = false;
        break;
      }

      case 'observe_identity_change': {
        const violated = this.state.identityState === 'verification_violation';
        this.state.profileBadge = this.state.identityState;
        this.state.timelineWarning = violated;
        this.state.roomMemberWarning = violated;
        this.state.verifyActionVisible = !violated;
        this.state.withdrawVerificationActionVisible = violated;
        this.state.profileWarningVisible = violated;
        break;
      }

      default:
        throw new Error(`Unsupported UserVerification event: ${event.name}`);
    }

    return this.snapshot();
  }
}
