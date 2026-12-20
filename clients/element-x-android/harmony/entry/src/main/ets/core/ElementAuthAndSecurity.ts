// Ported from io.element.android.{features.ftue, features.onboarding, features.lockscreen, features.signedout, libraries.qrcode, libraries.push, libraries.troubleshoot}
// Source boundary: Element X Android v0.5.0 (5a2d19f7f25f).

export interface FtueProgressState {
  welcomeCompleted: boolean;
  notificationsPrompted: boolean;
  analyticsPrompted: boolean;
  pinSetupCompleted: boolean;
}

export function nextFtueStep(state: FtueProgressState): 'welcome' | 'notifications' | 'analytics' | 'pin' | 'done' {
  if (!state.welcomeCompleted) {
    return 'welcome';
  }
  if (!state.notificationsPrompted) {
    return 'notifications';
  }
  if (!state.analyticsPrompted) {
    return 'analytics';
  }
  if (!state.pinSetupCompleted) {
    return 'pin';
  }
  return 'done';
}

export class PinLockScreenController {
  private pinHash: string = '';
  private failedAttempts: number = 0;
  private locked: boolean = false;
  readonly maxAttempts: number = 5;

  hasPin(): boolean {
    return this.pinHash.length > 0;
  }

  isLocked(): boolean {
    return this.locked;
  }

  configurePin(pin: string): boolean {
    if (!/^\d{4}$/.test(pin.trim())) {
      return false;
    }
    this.pinHash = 'pin:' + pin.trim();
    this.failedAttempts = 0;
    this.locked = true;
    return true;
  }

  unlock(candidate: string): 'unlocked' | 'wrong_pin' | 'wiped_session' {
    if (!this.hasPin()) {
      this.locked = false;
      return 'unlocked';
    }
    if ('pin:' + candidate.trim() === this.pinHash) {
      this.failedAttempts = 0;
      this.locked = false;
      return 'unlocked';
    }
    this.failedAttempts++;
    if (this.failedAttempts >= this.maxAttempts) {
      this.pinHash = '';
      return 'wiped_session';
    }
    return 'wrong_pin';
  }
}

export interface NotificationDiagnosticResult {
  pushSupported: boolean;
  permissionGranted: boolean;
  pusherRegistered: boolean;
  passed: boolean;
}

export function runNotificationTroubleshooter(
  pushSupported: boolean,
  permissionGranted: boolean,
  pusherRegistered: boolean
): NotificationDiagnosticResult {
  return {
    pushSupported,
    permissionGranted,
    pusherRegistered,
    passed: pushSupported && permissionGranted && pusherRegistered,
  };
}

export function buildMatrixToQrUrl(userIdOrRoomAlias: string): string {
  return 'https://matrix.to/#/' + encodeURIComponent(userIdOrRoomAlias.trim());
}
