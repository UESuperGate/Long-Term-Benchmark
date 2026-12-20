// Ported from org.wikipedia.richtext.{RichTextUtil, CustomHtmlParser, URLSpanNoUnderline, URLSpanBoldNoUnderline}
// (r/50566-r-2026-02-04 / 6a085362ecf74ff69a3abf689038ba2882976c07).

export interface RichSpan {
  text: string;
  start: number;
  end: number;
  bold: boolean;
  italic: boolean;
  underline: boolean;
  href: string | null;
  composing?: boolean;
}

function decodeEntities(value: string): string {
  return value
    .replace(/&nbsp;/g, ' ')
    .replace(/&amp;/g, '&')
    .replace(/&lt;/g, '<')
    .replace(/&gt;/g, '>')
    .replace(/&quot;/g, '"')
    .replace(/&#39;/g, "'");
}

function removeStyleAndScriptBlocks(html: string): string {
  return html
    .replace(/<style\b[^>]*>[\s\S]*?<\/style>/gi, '')
    .replace(/<script\b[^>]*>[\s\S]*?<\/script>/gi, '');
}

export function stripHtml(html: string | null | undefined): string {
  if (!html) {
    return '';
  }
  const cleaned = removeStyleAndScriptBlocks(html).replace(/<[^>]*>/g, '');
  return decodeEntities(cleaned);
}

export function parseRichText(html: string): RichSpan[] {
  const cleaned = removeStyleAndScriptBlocks(html || '');
  const spans: RichSpan[] = [];
  const tokenRegex = /(<\/?[a-zA-Z0-9]+(?:\s+[^>]*)?>)|([^<]+)/g;
  let boldDepth = 0;
  let italicDepth = 0;
  let underlineDepth = 0;
  const hrefStack: string[] = [];
  let offset = 0;
  let match: RegExpExecArray | null = tokenRegex.exec(cleaned);
  while (match !== null) {
    const tag = match[1];
    const textChunk = match[2];
    if (tag) {
      const lower = tag.toLowerCase();
      if (lower.startsWith('<b>') || lower.startsWith('<b ') || lower.startsWith('<strong>') || lower.startsWith('<strong ')) {
        boldDepth += 1;
      } else if (lower === '</b>' || lower === '</strong>') {
        boldDepth = Math.max(0, boldDepth - 1);
      } else if (lower.startsWith('<i>') || lower.startsWith('<i ') || lower.startsWith('<em>') || lower.startsWith('<em ')) {
        italicDepth += 1;
      } else if (lower === '</i>' || lower === '</em>') {
        italicDepth = Math.max(0, italicDepth - 1);
      } else if (lower.startsWith('<u>') || lower.startsWith('<u ')) {
        underlineDepth += 1;
      } else if (lower === '</u>') {
        underlineDepth = Math.max(0, underlineDepth - 1);
      } else if (lower.startsWith('<a ') || lower === '<a>') {
        const hrefMatch = /\bhref\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s>]+))/i.exec(tag);
        const hrefValue = hrefMatch ? (hrefMatch[1] || hrefMatch[2] || hrefMatch[3] || '') : '';
        hrefStack.push(hrefValue);
      } else if (lower === '</a>') {
        if (hrefStack.length > 0) {
          hrefStack.pop();
        }
      }
    } else if (textChunk) {
      const text = decodeEntities(textChunk);
      if (text.length > 0) {
        const href = hrefStack.length > 0 ? hrefStack[hrefStack.length - 1] : null;
        const start = offset;
        const end = offset + text.length;
        offset = end;
        spans.push({
          text,
          start,
          end,
          bold: boldDepth > 0,
          italic: italicDepth > 0,
          underline: href !== null ? false : underlineDepth > 0,
          href,
        });
      }
    }
    match = tokenRegex.exec(cleaned);
  }
  return spans;
}

export function removeUnderlinesAndMakeBold(spans: RichSpan[]): RichSpan[] {
  return spans.map((span) => {
    const copy: RichSpan = {
      text: span.text,
      start: span.start,
      end: span.end,
      bold: span.href !== null ? true : span.bold,
      italic: span.italic,
      underline: span.href !== null ? false : span.underline,
      href: span.href,
    };
    if (span.composing !== undefined) {
      copy.composing = span.composing;
    }
    return copy;
  });
}

export function removeRange(text: string, startOneBased: number, endExclusive: number): string {
  if (startOneBased < 1 || endExclusive < startOneBased - 1 || endExclusive > text.length) {
    return text;
  }
  return text.slice(0, startOneBased - 1) + text.slice(endExclusive);
}
