// Ported from org.wordpress.android.{bloggingreminders, ui.bloggingreminders, ui.bloggingprompts, ui.qrcodeauth, widgets}
// Source boundary: WordPress-Android 23.6 (08547658c58a).

export interface BloggingReminderSchedule {
  siteId: number;
  enabledDays: number[]; // 1=Mon .. 7=Sun
  hour: number;
  minute: number;
  isPromptIncluded: boolean;
}

export interface BloggingPromptCard {
  promptId: number;
  text: string;
  dateKey: string;
  isAnswered: boolean;
  respondentsCount: number;
}

export interface QRCodeAuthSession {
  dataToken: string;
  browserLocation: string;
  verified: boolean;
}

export interface WidgetSiteBinding {
  widgetId: number;
  siteLocalId: number;
  kind: 'stats_views' | 'stats_today' | 'stats_all_time';
}

export function validateBloggingReminder(schedule: BloggingReminderSchedule): BloggingReminderSchedule {
  const days = schedule.enabledDays.filter((d: number, idx: number, arr: number[]) =>
    Number.isInteger(d) && d >= 1 && d <= 7 && arr.indexOf(d) === idx
  ).sort((a: number, b: number) => a - b);
  return {
    siteId: schedule.siteId,
    enabledDays: days,
    hour: Math.max(0, Math.min(23, Math.floor(schedule.hour))),
    minute: Math.max(0, Math.min(59, Math.floor(schedule.minute))),
    isPromptIncluded: schedule.isPromptIncluded,
  };
}

export function parseQRCodeAuthUri(uri: string): QRCodeAuthSession | null {
  const clean = uri.trim();
  if (!clean.includes('apps.wordpress.com/get') && !clean.includes('wordpress://qrcodeauth')) {
    return null;
  }
  const query = clean.split('?')[1] || '';
  let token = '';
  query.split('&').forEach((kv: string) => {
    const idx = kv.indexOf('=');
    if (idx > 0 && kv.slice(0, idx) === 'token') {
      token = decodeURIComponent(kv.slice(idx + 1));
    }
  });
  if (!token) {
    return null;
  }
  return { dataToken: token, browserLocation: clean, verified: false };
}
