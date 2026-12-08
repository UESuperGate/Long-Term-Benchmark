export class StringUtil {
  static fromHtml(source: string | null): string {
    if (source === null || source.length === 0) {
      return '';
    }
    return source
      .replace(new RegExp('<[^>]+>', 'g'), '')
      .replace(new RegExp('&amp;', 'g'), '&')
      .replace(new RegExp('&lt;', 'g'), '<')
      .replace(new RegExp('&gt;', 'g'), '>')
      .replace(new RegExp('&quot;', 'g'), '"')
      .replace(new RegExp('&#39;', 'g'), "'")
      .replace(new RegExp('&#039;', 'g'), "'");
  }

  static extractStringFromStyle(style: string, snippet: string | null): string | null {
    if (snippet === null || snippet.length === 0) {
      return null;
    }
    const regex = new RegExp(`<span\\s+class=["']${style}["']\\s*>([\\s\\S]*?)</span>`);
    const match = regex.exec(snippet);
    if (match === null || match.length < 2) {
      return null;
    }
    return StringUtil.fromHtml(match[1]);
  }
}
