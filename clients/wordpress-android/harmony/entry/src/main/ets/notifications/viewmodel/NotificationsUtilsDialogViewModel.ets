import { PushAuthDialogPendingAction } from '../model/NotificationsUtilsDialog/PushAuthTypes';

@ObservedV2
export class NotificationsUtilsDialogViewModel {
  @Trace pendingAction: PushAuthDialogPendingAction = PushAuthDialogPendingAction.NONE;

  private authToken: string = '';

  bindToken(token: string): void {
    this.authToken = token;
    this.pendingAction = PushAuthDialogPendingAction.NONE;
  }

  consumePendingAction(): PushAuthDialogPendingAction {
    const action: PushAuthDialogPendingAction = this.pendingAction;
    this.pendingAction = PushAuthDialogPendingAction.NONE;
    return action;
  }

  onApprovePressed(): void {
    this.sendTwoFactorAuthToken(this.authToken);
    this.pendingAction = PushAuthDialogPendingAction.DISMISS;
  }

  onIgnorePressed(): void {
    // TODO(data-layer): AnalyticsTracker.Stat.PUSH_AUTHENTICATION_IGNORED
    this.pendingAction = PushAuthDialogPendingAction.DISMISS;
  }

  /** NotificationsUtils.sendTwoFactorAuthToken — callable from host when notification action auto-approves. */
  sendTwoFactorAuthToken(token: string): void {
    if (token.length === 0) {
      return;
    }
    // TODO(data-layer): POST .../me/two-step/push-authentication (action authorize_login, push_token) — NotificationsUtils.java:449
    // TODO(data-layer): Analytics PUSH_AUTHENTICATION_APPROVED; Volley error → PUSH_AUTHENTICATION_FAILED
  }
}