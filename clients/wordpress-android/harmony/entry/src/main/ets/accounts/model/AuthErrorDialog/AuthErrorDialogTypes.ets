import { SiteReference } from '../../../siteSettings/model/BlogPreferencesPage/SiteReference';

/** AuthErrorDialogFragment.DEFAULT_RESOURCE_ID */
export const AUTH_ERROR_DEFAULT_RESOURCE_ID: number = -1;

export enum AuthErrorDialogPendingAction {
  NONE = 0,
  DISMISS = 1,
  OPEN_BLOG_SETTINGS = 2
}

export interface AuthErrorDialogConfigureInput {
  titleResourceId: number;
  messageResourceId: number;
  customTitle: ResourceStr;
  customMessage: ResourceStr;
  site: SiteReference | null;
}

export interface AuthErrorDialogBlogSettingsPayload {
  site: SiteReference;
}

export function defaultAuthErrorDialogConfigureInput(): AuthErrorDialogConfigureInput {
  const input: AuthErrorDialogConfigureInput = {
    titleResourceId: AUTH_ERROR_DEFAULT_RESOURCE_ID,
    messageResourceId: AUTH_ERROR_DEFAULT_RESOURCE_ID,
    customTitle: $r('app.string.connection_error'),
    customMessage: $r('app.string.incorrect_credentials'),
    site: null
  };
  return input;
}