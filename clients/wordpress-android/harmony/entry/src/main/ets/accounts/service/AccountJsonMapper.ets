import { AccountRecord } from '../../persistence/AccountLocalStore';

export interface AccountSettingsJson {
  user_login?: string;
  display_name?: string;
  user_email?: string;
  new_user_email?: string;
  user_email_change_pending?: boolean;
  primary_site_ID?: number;
  user_URL?: string;
  user_login_can_be_changed?: boolean;
}

function cloneAccountRecord(base: AccountRecord): AccountRecord {
  return {
    localId: base.localId,
    userName: base.userName,
    displayName: base.displayName,
    email: base.email,
    newEmail: base.newEmail,
    pendingEmailChange: base.pendingEmailChange,
    primarySiteId: base.primarySiteId,
    webAddress: base.webAddress,
    userLoginCanBeChanged: base.userLoginCanBeChanged
  };
}

export function mapSettingsToAccount(base: AccountRecord, json: AccountSettingsJson): AccountRecord {
  const next: AccountRecord = cloneAccountRecord(base);
  if (json.user_login !== undefined) {
    next.userName = json.user_login;
  }
  if (json.display_name !== undefined) {
    next.displayName = json.display_name;
  }
  if (json.user_email !== undefined) {
    next.email = json.user_email;
  }
  if (json.new_user_email !== undefined) {
    next.newEmail = json.new_user_email;
  }
  if (json.user_email_change_pending !== undefined) {
    next.pendingEmailChange = json.user_email_change_pending;
  }
  if (json.primary_site_ID !== undefined) {
    next.primarySiteId = json.primary_site_ID;
  }
  if (json.user_URL !== undefined) {
    next.webAddress = json.user_URL;
  }
  if (json.user_login_can_be_changed !== undefined) {
    next.userLoginCanBeChanged = json.user_login_can_be_changed;
  }
  return next;
}

export function parseApiError(body: string): string {
  if (body.length === 0) {
    return '';
  }
  try {
    const json = JSON.parse(body) as Record<string, Object>;
    if (typeof json.error === 'string') {
      return json.error;
    }
    if (typeof json.message === 'string') {
      return json.message;
    }
  } catch (_e) {
    return '';
  }
  return '';
}

export function isReauthorizationRequired(body: string, statusCode: number): boolean {
  if (statusCode === 401) {
    return true;
  }
  try {
    const json = JSON.parse(body) as Record<string, string>;
    return json.error === 'reauthorization_required';
  } catch (_e) {
    return false;
  }
}