import { AppLog } from '../support/logging/AppLog';
import { AppLogTag } from '../support/logging/AppLogTag';

/** Nosara Stat mirrors for sharing button prefs. PublicizeButtonPrefsFragment.java:184,187 */
export class PublicizeAnalytics {
  static trackSharingButtonsChanged(): void {
    AppLog.d(AppLogTag.SUPPORT, 'Stat.SHARING_BUTTONS_EDIT_SHARING_BUTTONS_CHANGED');
  }

  static trackMoreSharingButtonsChanged(): void {
    AppLog.d(AppLogTag.SUPPORT, 'Stat.SHARING_BUTTONS_EDIT_MORE_SHARING_BUTTONS_CHANGED');
  }

  static trackSharingButtonsOpened(): void {
    AppLog.d(AppLogTag.SUPPORT, 'Stat.OPENED_SHARING_BUTTON_MANAGEMENT');
  }
}