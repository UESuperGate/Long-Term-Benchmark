import {
  AUTH_ERROR_DEFAULT_RESOURCE_ID,
  AuthErrorDialogBlogSettingsPayload,
  AuthErrorDialogConfigureInput,
  AuthErrorDialogPendingAction
} from '../model/AuthErrorDialog/AuthErrorDialogTypes';
import { SiteReference } from '../../siteSettings/model/BlogPreferencesPage/SiteReference';
import { SiteRecord } from '../../persistence/model/SiteRecord';

/** AuthErrorDialogFragment — title/message/site args and button outcomes. */
@ObservedV2
export class AuthErrorDialogViewModel {
  @Trace title: ResourceStr = $r('app.string.connection_error');
  @Trace message: ResourceStr = $r('app.string.incorrect_credentials');
  @Trace site: SiteReference | null = null;
  @Trace pendingAction: AuthErrorDialogPendingAction = AuthErrorDialogPendingAction.NONE;
  private blogSettingsPayload: AuthErrorDialogBlogSettingsPayload | null = null;

  setArgs(input: AuthErrorDialogConfigureInput): void {
    this.site = input.site;
    if (input.titleResourceId !== AUTH_ERROR_DEFAULT_RESOURCE_ID) {
      this.title = input.customTitle;
    } else {
      this.title = $r('app.string.connection_error');
    }
    if (input.messageResourceId !== AUTH_ERROR_DEFAULT_RESOURCE_ID) {
      this.message = input.customMessage;
    } else {
      this.message = $r('app.string.incorrect_credentials');
    }
    this.pendingAction = AuthErrorDialogPendingAction.NONE;
    this.blogSettingsPayload = null;
  }

  onCancelTapped(): void {
    this.pendingAction = AuthErrorDialogPendingAction.DISMISS;
  }

  onSettingsTapped(): void {
    if (this.site === null) {
      this.pendingAction = AuthErrorDialogPendingAction.DISMISS;
      return;
    }
    const payload: AuthErrorDialogBlogSettingsPayload = { site: this.site };
    this.blogSettingsPayload = payload;
    this.pendingAction = AuthErrorDialogPendingAction.OPEN_BLOG_SETTINGS;
  }

  consumePendingAction(): AuthErrorDialogPendingAction {
    const action = this.pendingAction;
    this.pendingAction = AuthErrorDialogPendingAction.NONE;
    return action;
  }

  takeBlogSettingsPayload(): AuthErrorDialogBlogSettingsPayload {
    const payload = this.blogSettingsPayload;
    if (payload !== null) {
      this.blogSettingsPayload = null;
      return payload;
    }
    if (this.site !== null) {
      const fallback: AuthErrorDialogBlogSettingsPayload = { site: this.site };
      return fallback;
    }
    const emptyRecord: SiteRecord = {
      localId: 0,
      siteId: 0,
      name: '',
      url: '',
      isWpCom: false,
      isUsingWpComRestApi: false,
      apiRestUsername: '',
      apiRestPassword: ''
    };
    const emptySite = new SiteReference(emptyRecord);
    const emptyPayload: AuthErrorDialogBlogSettingsPayload = { site: emptySite };
    return emptyPayload;
  }
}