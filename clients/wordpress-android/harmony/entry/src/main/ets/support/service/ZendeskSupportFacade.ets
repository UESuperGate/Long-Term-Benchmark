import { appPreferencesStore } from '../../persistence/AppPreferencesStore';
import {
  PREF_SUPPORT_USER_EMAIL,
  PREF_SUPPORT_USER_NAME
} from '../../persistence/SupportPreferenceKeys';
import { AppLog } from '../logging/AppLog';
import { AppLogTag } from '../logging/AppLogTag';

export interface ZendeskUploadFile {
  path: string;
  fileName: string;
  mimeType: string;
}

export interface ZendeskCreateRequestParams {
  description: string;
  extraTags: string[];
  attachmentTokens: string[];
  originFeedbackForm: boolean;
}

export interface ZendeskSupportProvider {
  isEnabled(): boolean;
  createAnonymousIdentityIfNeeded(): Promise<void>;
  setIdentity(email: string, name: string): Promise<void>;
  uploadAttachments(files: ZendeskUploadFile[]): Promise<string[]>;
  createRequest(params: ZendeskCreateRequestParams): Promise<void>;
}

let providerInstance: ZendeskSupportProvider | undefined = undefined;

export function registerZendeskSupportProvider(provider: ZendeskSupportProvider): void {
  providerInstance = provider;
}

export function getZendeskSupportProvider(): ZendeskSupportProvider | undefined {
  return providerInstance;
}

export class ZendeskSupportFacade {
  static async ensureAnonymousIdentity(): Promise<void> {
    const email = await appPreferencesStore.getString(PREF_SUPPORT_USER_EMAIL, '');
    if (email.length > 0) {
      return;
    }
    const anonEmail = `mobile-feedback+${Date.now()}@users.noreply.wordpress.com`;
    await appPreferencesStore.setString(PREF_SUPPORT_USER_EMAIL, anonEmail);
    await appPreferencesStore.setString(PREF_SUPPORT_USER_NAME, 'Anonymous');
    const provider = getZendeskSupportProvider();
    if (provider !== undefined && provider.isEnabled()) {
      await provider.createAnonymousIdentityIfNeeded();
      await provider.setIdentity(anonEmail, 'Anonymous');
    }
  }

  static async saveSupportIdentity(email: string, name: string): Promise<void> {
    await appPreferencesStore.setString(PREF_SUPPORT_USER_EMAIL, email);
    await appPreferencesStore.setString(PREF_SUPPORT_USER_NAME, name);
    const provider = getZendeskSupportProvider();
    if (provider !== undefined && provider.isEnabled()) {
      await provider.setIdentity(email, name);
    }
  }

  static async getSupportEmail(): Promise<string> {
    return await appPreferencesStore.getString(PREF_SUPPORT_USER_EMAIL, '');
  }

  static hasValidSupportEmail(email: string): boolean {
    return /^[a-zA-Z0-9+._%\-]{1,256}@[a-zA-Z0-9][a-zA-Z0-9\-]*(\.[a-zA-Z0-9][a-zA-Z0-9\-]*)+$/.test(email);
  }

  static async submitFeedback(
    description: string,
    attachmentTokens: string[]
  ): Promise<string | undefined> {
    const provider = getZendeskSupportProvider();
    if (provider === undefined || !provider.isEnabled()) {
      AppLog.e(AppLogTag.SUPPORT, 'Zendesk provider is not initialized');
      return undefined;
    }
    await ZendeskSupportFacade.ensureAnonymousIdentity();
    try {
      await provider.createRequest({
        description: description,
        extraTags: ['in_app_feedback', 'DocsBot'],
        attachmentTokens: attachmentTokens,
        originFeedbackForm: true
      });
      return undefined;
    } catch (e) {
      const msg = e instanceof Error ? e.message : `${e}`;
      AppLog.e(AppLogTag.SUPPORT, `Failed to submit feedback form: ${msg}`);
      return msg.length > 0 ? msg : undefined;
    }
  }

  static async uploadFeedbackAttachments(files: ZendeskUploadFile[]): Promise<string[]> {
    const provider = getZendeskSupportProvider();
    if (provider === undefined || !provider.isEnabled()) {
      throw new Error('Unable to upload attachments (null provider)');
    }
    return await provider.uploadAttachments(files);
  }

  static async submitChatTicket(description: string, extraTags: string[]): Promise<string | undefined> {
    const provider = getZendeskSupportProvider();
    if (provider === undefined || !provider.isEnabled()) {
      return 'Zendesk is not available';
    }
    try {
      await provider.createRequest({
        description: description,
        extraTags: extraTags.concat(['DocsBot']),
        attachmentTokens: [],
        originFeedbackForm: false
      });
      return undefined;
    } catch (e) {
      return e instanceof Error ? e.message : `${e}`;
    }
  }
}