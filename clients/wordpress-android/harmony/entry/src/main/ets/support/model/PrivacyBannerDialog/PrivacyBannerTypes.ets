/** PrivacyBannerFragment.kt companion TAG */
export const PRIVACY_BANNER_FRAGMENT_TAG: string = 'PRIVACY_BANNER_FRAGMENT';

export enum PrivacyBannerPendingAction {
  NONE = 0,
  DISMISS = 1,
  SHOW_SETTINGS = 2,
  SHOW_ERROR_ON_SETTINGS = 3
}