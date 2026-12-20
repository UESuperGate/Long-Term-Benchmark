// Ported from org.wordpress.android.{ui.prefs.*, support.*}
// Source boundary: WordPress-Android 23.6 (08547658c58a).

import { redactSecretValue } from './FluxCEncryption';

export interface WordPressAppPrefs {
  themeMode: 'system' | 'light' | 'dark';
  gutenbergDefaultForNewPosts: boolean;
  maxImageUploadWidth: number;
  imageUploadQuality: number;
  stripImageLocation: boolean;
  analyticsEnabled: boolean;
}

export function defaultWordPressAppPrefs(): WordPressAppPrefs {
  return {
    themeMode: 'system',
    gutenbergDefaultForNewPosts: true,
    maxImageUploadWidth: 2000,
    imageUploadQuality: 85,
    stripImageLocation: false,
    analyticsEnabled: true,
  };
}

export function validateAppPrefs(prefs: WordPressAppPrefs): WordPressAppPrefs {
  const quality = Math.max(40, Math.min(100, Math.round(prefs.imageUploadQuality)));
  const maxWidth = prefs.maxImageUploadWidth <= 0 ? 0 : Math.max(300, Math.min(4000, Math.round(prefs.maxImageUploadWidth)));
  return {
    themeMode: prefs.themeMode,
    gutenbergDefaultForNewPosts: prefs.gutenbergDefaultForNewPosts,
    maxImageUploadWidth: maxWidth,
    imageUploadQuality: quality,
    stripImageLocation: prefs.stripImageLocation,
    analyticsEnabled: prefs.analyticsEnabled,
  };
}

export interface SupportTicketPayload {
  subject: string;
  message: string;
  contactEmail: string;
  redactedLogs: string;
  siteUrl: string;
}

export function sanitizeSupportLogs(lines: string[]): string {
  return lines
    .map((line: string) =>
      line
        .replace(/(password|token|authorization)\s*[:=]\s*(?:Bearer\s+|Basic\s+)?\S+/gi, (_full: string, key: string) => key + '=****')
        .replace(/\b(?:Bearer|Basic)\s+[A-Za-z0-9+/_=-]+/gi, 'Auth ' + redactSecretValue('REDACTED', 2))
    )
    .join('\n');
}

export function buildSupportTicket(
  subject: string,
  message: string,
  contactEmail: string,
  siteUrl: string,
  logLines: string[]
): SupportTicketPayload {
  const cleanSubject = subject.trim();
  const cleanMessage = message.trim();
  const cleanEmail = contactEmail.trim();
  if (!cleanSubject || !cleanMessage) {
    throw new Error('Enter a support subject and message');
  }
  if (!cleanEmail.includes('@')) {
    throw new Error('Enter a valid contact email');
  }
  return {
    subject: cleanSubject,
    message: cleanMessage,
    contactEmail: cleanEmail,
    redactedLogs: sanitizeSupportLogs(logLines),
    siteUrl: siteUrl.trim(),
  };
}
