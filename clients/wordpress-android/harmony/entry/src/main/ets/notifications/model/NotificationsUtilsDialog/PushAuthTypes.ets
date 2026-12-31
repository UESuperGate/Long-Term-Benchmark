/** NotificationsUtils.java — push login confirmation extras and REST endpoint. */

export const ARG_PUSH_AUTH_TOKEN: string = 'arg_push_auth_token';
export const ARG_PUSH_AUTH_TITLE: string = 'arg_push_auth_title';
export const ARG_PUSH_AUTH_MESSAGE: string = 'arg_push_auth_message';
export const ARG_PUSH_AUTH_EXPIRES: string = 'arg_push_auth_expires';
/** NotificationsProcessingService.ARG_ACTION_AUTH_APPROVE (Android typo preserved). */
export const ARG_ACTION_AUTH_APPROVE: string = 'action_auth_aprove';

export const PUSH_AUTH_ENDPOINT: string =
  'https://public-api.wordpress.com:443/rest/v1.1/me/two-step/push-authentication';

export interface PushAuthLaunchParams {
  arg_push_auth_token?: string;
  arg_push_auth_title?: string;
  arg_push_auth_message?: string;
  arg_push_auth_expires?: number;
  action_auth_aprove?: string;
}

export interface PushAuthDialogPayload {
  token: string;
  title: string;
  message: string;
}

export type PushAuthGateResult = 'absent' | 'expired' | 'valid';

export enum PushAuthDialogPendingAction {
  NONE = 'none',
  DISMISS = 'dismiss'
}