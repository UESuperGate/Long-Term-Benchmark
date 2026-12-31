const PHONE_PATTERN = /\+?\d[\d\s\-()]{6,}\d/g;
const EMAIL_PATTERN = /[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}/g;

export class LogScrubber {
  static scrubLine(line: string): string {
    let out = line.replace(PHONE_PATTERN, (match) => LogScrubber.redactPhone(match));
    out = out.replace(EMAIL_PATTERN, (match) => LogScrubber.redactEmail(match));
    return out;
  }

  private static redactPhone(value: string): string {
    const digits = value.replace(/\D/g, '');
    if (digits.length < 4) {
      return '[PHONE]';
    }
    return `+${digits.substring(0, 2)}${'*'.repeat(Math.max(0, digits.length - 4))}${digits.substring(digits.length - 2)}`;
  }

  private static redactEmail(value: string): string {
    const at = value.indexOf('@');
    if (at <= 0) {
      return '[EMAIL]';
    }
    return `${value.charAt(0)}***${value.substring(at)}`;
  }
}