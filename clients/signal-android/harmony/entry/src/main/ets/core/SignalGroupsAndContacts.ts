// Ported from org.thoughtcrime.securesms.{recipients, contacts, contactshare, groups, invites, nicknames, profiles, blocked, phonenumbers, avatar} + contacts/lib
// Source boundary: Signal Android v7.40.2 (556bcda58ae6).

export type GroupMemberRole = 'DEFAULT' | 'ADMINISTRATOR';

export interface SignalRecipientRecord {
  recipientId: string;
  e164: string;
  profileName: string;
  nickname: string;
  blocked: boolean;
  isGroup: boolean;
}

export interface GroupV2Metadata {
  groupId: string;
  title: string;
  description: string;
  inviteLinkUrl: string;
  announcementsOnly: boolean;
  members: Record<string, GroupMemberRole>;
}

export function displayNameForRecipient(rec: SignalRecipientRecord): string {
  return rec.nickname.trim() || rec.profileName.trim() || rec.e164.trim() || 'Unknown contact';
}

export function normalizePhoneNumberE164(rawPhone: string, defaultCountryDialCode: string = '+1'): string | null {
  const clean = rawPhone.trim();
  const digits = clean.replace(/\D+/g, '');
  if (digits.length < 7 || digits.length > 15) {
    return null;
  }
  if (clean.startsWith('+')) {
    return '+' + digits;
  }
  const dialDigits = defaultCountryDialCode.replace(/\D+/g, '') || '1';
  return '+' + (digits.startsWith(dialDigits) && digits.length >= 10 ? digits : dialDigits + digits);
}

export function isGroupAdmin(group: GroupV2Metadata, recipientId: string): boolean {
  return group.members[recipientId] === 'ADMINISTRATOR';
}

export function isValidSignalGroupInviteUrl(url: string): boolean {
  return /^https:\/\/signal\.group\/#[A-Za-z0-9_-]{8,}$/.test(url.trim());
}
