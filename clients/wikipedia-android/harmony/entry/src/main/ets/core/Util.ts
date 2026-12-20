// Ported from org.wikipedia.util.{DateUtil, ImageUrlUtil, StringUtil, FileUtil}
// (r/50566-r-2026-02-04 / 6a085362ecf74ff69a3abf689038ba2882976c07).

const WIDTH_IN_IMAGE_URL_REGEX = /\/(page\d+-)?(\d+)(px-)/;

export class ImageUrlUtil {
  static getUrlForPreferredSize(original: string, size: number): string {
    if (!original || size <= 0) {
      return original;
    }
    const match = WIDTH_IN_IMAGE_URL_REGEX.exec(original);
    if (!match) {
      return original;
    }
    const currentWidth = Number(match[2]);
    if (currentWidth === size) {
      return original;
    }
    const prefix = match[1] || '';
    return original.replace(WIDTH_IN_IMAGE_URL_REGEX, '/' + prefix + String(size) + '$3');
  }

  static insertLangIntoThumbUrl(original: string, lang: string): string {
    if (!original || !lang.trim()) {
      return original;
    }
    const match = WIDTH_IN_IMAGE_URL_REGEX.exec(original);
    if (!match || Number(match[2]) <= 0) {
      return original;
    }
    const prefix = match[1] || '';
    return original.replace(WIDTH_IN_IMAGE_URL_REGEX, '/' + prefix + 'lang' + lang.trim() + '-' + match[2] + '$3');
  }

  static isGif(url: string | null | undefined): boolean {
    if (!url) {
      return false;
    }
    return url.trim().toLowerCase().endsWith('.gif');
  }
}

export class DateUtil {
  static iso8601DateParse(dateText: string): Date {
    const ms = Date.parse(dateText);
    if (!Number.isFinite(ms)) {
      throw new Error('Invalid ISO8601 date: ' + dateText);
    }
    return new Date(ms);
  }

  static iso8601DateFormat(date: Date): string {
    return date.toISOString();
  }

  static utcDayKey(timestampMs: number): string {
    return new Date(timestampMs).toISOString().slice(0, 10);
  }

  static daysAgo(timestampMs: number, nowMs: number = Date.now()): number {
    const dayMs = 24 * 60 * 60 * 1000;
    return Math.max(0, Math.floor((nowMs - timestampMs) / dayMs));
  }
}

export class StringUtil {
  static fromHtml(html: string): string {
    return html
      .replace(/<[^>]*>/g, ' ')
      .replace(/&nbsp;/g, ' ')
      .replace(/&amp;/g, '&')
      .replace(/&lt;/g, '<')
      .replace(/&gt;/g, '>')
      .replace(/&quot;/g, '"')
      .replace(/&#39;/g, "'")
      .replace(/\s+/g, ' ')
      .trim();
  }

  static addUnderscores(title: string): string {
    return title.trim().replace(/\s+/g, '_');
  }

  static removeUnderscores(title: string): string {
    return title.replace(/_/g, ' ').trim();
  }

  static sanitizeFileName(name: string): string {
    return name.replace(/[\\/:*?"<>|]/g, '_').trim();
  }
}
