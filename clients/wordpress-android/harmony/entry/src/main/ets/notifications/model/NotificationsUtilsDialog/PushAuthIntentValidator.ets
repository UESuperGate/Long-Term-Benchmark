import {
  PushAuthDialogPayload,
  PushAuthGateResult,
  PushAuthLaunchParams
} from './PushAuthTypes';

/** NotificationsUtils.validate2FAuthorizationTokenFromIntentExtras + showPushAuthAlert guards. */
export class PushAuthIntentValidator {
  static evaluateGate(params: PushAuthLaunchParams | undefined): PushAuthGateResult {
    if (params === undefined) {
      return 'absent';
    }
    const token: string = params.arg_push_auth_token ?? '';
    if (token.length === 0) {
      return 'absent';
    }
    const expires: number = params.arg_push_auth_expires ?? 0;
    const nowSeconds: number = Math.floor(Date.now() / 1000);
    if (expires > 0 && nowSeconds > expires) {
      return 'expired';
    }
    return 'valid';
  }

  static readDialogPayload(params: PushAuthLaunchParams | undefined): PushAuthDialogPayload | null {
    if (params === undefined) {
      return null;
    }
    const token: string = params.arg_push_auth_token ?? '';
    const title: string = params.arg_push_auth_title ?? '';
    const message: string = params.arg_push_auth_message ?? '';
    if (token.length === 0 || title.length === 0 || message.length === 0) {
      return null;
    }
    const payload: PushAuthDialogPayload = {
      token: token,
      title: title,
      message: message
    };
    return payload;
  }

  static shouldAutoApprove(params: PushAuthLaunchParams | undefined): boolean {
    if (params === undefined) {
      return false;
    }
    const action: string = params.action_auth_aprove ?? '';
    return action === 'action_auth_aprove';
  }
}