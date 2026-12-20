import { htmlText } from './WikiModel';
import { sanitizeReferenceHtml } from './ReaderReferences';

// Android PageIssuesDialog + PCS Footer MenuItemType.pageIssues (.mbox-text-span).
export interface PageIssue { html: string; text: string; }

export function pageIssueBody(issue: PageIssue): string {
  const plain = htmlText(sanitizeReferenceHtml(issue.html || issue.text || ''))
    .replace(/&nbsp;/gi, ' ')
    .replace(/&#160;/g, ' ')
    .replace(/\s+/g, ' ')
    .trim();
  return plain || (issue.text || '').trim();
}

export function pageIssuesFromHtml(html: string): PageIssue[] {
  const result: PageIssue[] = [];
  // Live mobile-html uses <div class="mbox-text-span"> (PCS querySelector), not only <span>.
  const pattern = /<(div|span)\b([^>]*)>([\s\S]*?)<\/\1>/gi;
  let match: RegExpExecArray | null;
  while ((match = pattern.exec(html)) !== null) {
    const classMatch = /class\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s>]+))/i.exec(match[2]);
    const className = classMatch ? (classMatch[1] || classMatch[2] || classMatch[3] || '') : '';
    if (!/\bmbox-text-span\b/i.test(className)) continue;
    const inner = match[3]
      .replace(/<[^>]*\bclass=["'][^"']*\bhide-when-compact\b[^"']*["'][^>]*>[\s\S]*?<\/[^>]+>/gi, '')
      .replace(/<[^>]*\bclass=["'][^"']*\bcollapsed\b[^"']*["'][^>]*>[\s\S]*?<\/[^>]+>/gi, '');
    const clean = sanitizeReferenceHtml(inner);
    const text = pageIssueBody({ html: clean, text: '' });
    if (!text) continue;
    result.push({ html: clean, text });
  }
  return result;
}

export function parsePageIssuesPayload(raw: string): PageIssue[] {
  if (!raw || raw === 'null' || raw === 'undefined') return [];
  let text = raw.trim();
  // ArkWeb runJavaScript may JSON-encode the returned string once more.
  if ((text.startsWith('"') && text.endsWith('"')) || (text.startsWith("'") && text.endsWith("'"))) {
    try { text = JSON.parse(text) as string; } catch (_) { /* keep original */ }
  }
  if (!text || text === 'null' || text === 'undefined') return [];
  const data = JSON.parse(text) as Object;
  const rows: PageIssue[] = [];
  const source = Array.isArray(data) ? data : (data ? [data] : []);
  for (let index = 0; index < source.length; index++) {
    const item = source[index] as Record<string, Object>;
    if (!item) continue;
    const htmlValue = item['html'];
    const textValue = item['text'];
    const htmlRaw = typeof htmlValue === 'string' ? htmlValue as string : (typeof textValue === 'string' ? textValue as string : '');
    if (!htmlRaw) continue;
    const html = sanitizeReferenceHtml(htmlRaw);
    const text = pageIssueBody({ html, text: typeof textValue === 'string' ? textValue as string : '' });
    if (!text) continue;
    rows.push({ html, text });
  }
  return rows;
}

export function readPageIssuesPayloadScript(): string {
  return '(function(){try{return JSON.stringify(window.__wikiPageIssuesPayload||null);}catch(e){return "null";}})()';
}
