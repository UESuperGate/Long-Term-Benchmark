// Ported from org.thoughtcrime.securesms.{notifications, permissions, deeplinks, help, banner, badges, billing, subscription}
// Source boundary: Signal Android v7.40.2 (556bcda58ae6).

export type NotificationDisplayPrivacy = 'NAME_AND_MESSAGE' | 'NAME_ONLY' | 'NO_NAME_OR_MESSAGE';

export interface BadgePlanTier {
  id: string;
  name: string;
  amountCents: number;
  currency: string;
  recurringMonthly: boolean;
}

export function formatNotificationPreview(senderName: string, body: string, mode: NotificationDisplayPrivacy): string {
  if (mode === 'NO_NAME_OR_MESSAGE') {
    return 'New message';
  }
  if (mode === 'NAME_ONLY') {
    return senderName.trim() || 'New message';
  }
  return (senderName.trim() ? senderName.trim() + ': ' : '') + body.trim();
}

export interface SignalDeepLinkTarget {
  kind: 'username' | 'phone' | 'group' | 'proxy' | 'unknown';
  value: string;
}

export function parseSignalDeepLink(uri: string): SignalDeepLinkTarget {
  const clean = uri.trim();
  if (clean.startsWith('https://signal.me/#p/') || clean.startsWith('sgnl://signal.me/#p/')) {
    const idx = clean.indexOf('#p/');
    return { kind: 'phone', value: decodeURIComponent(clean.slice(idx + 3)) };
  }
  if (clean.startsWith('https://signal.me/#u/') || clean.startsWith('sgnl://signal.me/#u/')) {
    const idx = clean.indexOf('#u/');
    return { kind: 'username', value: decodeURIComponent(clean.slice(idx + 3)) };
  }
  if (clean.startsWith('https://signal.group/#')) {
    return { kind: 'group', value: clean };
  }
  if (clean.startsWith('https://signal.tube/#')) {
    return { kind: 'proxy', value: clean };
  }
  return { kind: 'unknown', value: clean };
}

export function redactSignalSupportLog(text: string): string {
  return text
    .replace(/\+\d{7,15}/g, '+***REDACTED***')
    .replace(/(password|token|secret|pin)\s*[:=]\s*\S+/gi, (_m: string, key: string) => key + '=****');
}

export function defaultSignalBadges(currency: string = 'USD'): BadgePlanTier[] {
  return [
    { id: 'boost', name: 'One-time Boost', amountCents: 1000, currency, recurringMonthly: false },
    { id: 'sustainer_5', name: 'Signal Sustainer', amountCents: 500, currency, recurringMonthly: true },
  ];
}
