export enum SupportHelperDialogPendingAction {
  NONE = 0,
  DISMISS = 1,
  CONFIRMED = 2
}

export interface SupportIdentitySuggestionPair {
  email: string;
  name: string;
}

/** Mirrors SupportHelper.getSupportEmailAndNameSuggestion (SupportHelper.kt:69-78). */
export class SupportIdentitySuggestions {
  static getSupportEmailAndNameSuggestion(
    accountEmail: string,
    accountDisplayName: string,
    siteEmail: string,
    siteUsername: string
  ): SupportIdentitySuggestionPair {
    let emailSuggestion = '';
    if (accountEmail.length > 0) {
      emailSuggestion = accountEmail;
    } else if (siteEmail.length > 0) {
      emailSuggestion = siteEmail;
    }
    let nameSuggestion = '';
    if (accountDisplayName.length > 0) {
      nameSuggestion = accountDisplayName;
    } else if (siteUsername.length > 0) {
      nameSuggestion = siteUsername;
    }
    const pair: SupportIdentitySuggestionPair = { email: emailSuggestion, name: nameSuggestion };
    return pair;
  }
}