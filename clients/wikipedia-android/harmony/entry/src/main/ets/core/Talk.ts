import { TalkItem, TalkTemplate, PageRef, languageHost, escapeHtml, htmlText } from './WikiModel';
import { talkTemplateSubjects, talkTemplateBodies, talkTemplateTitles, talkTemplateStrings } from './TalkTemplateData';

export function exampleTalkTemplates(language: string): TalkTemplate[] {
  let locale = language.toLowerCase();
  if (['zh-hant', 'zh-hk', 'zh-mo', 'zh-tw'].includes(locale)) locale = 'zh-tw';
  if (['zh-hans', 'zh-cn', 'zh-sg', 'zh-my'].includes(locale)) locale = 'zh-cn';
  const aliases: Record<string, string> = { 'he':'iw', 'id':'in', 'yi':'ji' };
  const base = locale.split('-')[0];
  const strings = talkTemplateStrings[locale] || talkTemplateStrings[aliases[base] || base] || talkTemplateStrings['en'];
  const read = (key: string): string => strings[key] || talkTemplateStrings['en'][key];
  return talkTemplateBodies.map((key, index) => ({ id:-index, type:0, order:index, title:talkTemplateTitles[index],
    subject:index ? read(talkTemplateSubjects[index - 1]) : '', message:read(key) }));
}
export function talkPreviewSource(subject: string, message: string): string {
  const title = subject.trim(), body = message.trim();
  return title ? '==' + title + '==\n' + body : body;
}
export function talkMessageSource(message: string, page: PageRef, sender: string, fromRevision: number = 0, toRevision: number = 0): string {
  if (![fromRevision,toRevision].every((value) => Number.isSafeInteger(value) && value >= 0)) throw new Error('Invalid discussion revision context');
  const recipient = page.title.slice(page.title.indexOf(':') + 1);
  const mention = '[[' + page.title + '|@' + recipient + ']]';
  const url = 'https://' + languageHost(page.language) + '.wikipedia.org/w/index.php?title=' + encodeURIComponent(page.title) + '&diff=' + toRevision + '&oldid=' + fromRevision + '&variant=' + encodeURIComponent(page.language);
  return message.trim().split('{{{username}}}').join(mention).split('{{{senderUserName}}}').join(sender).split('{{{diffLink}}}').join(url);
}

export function talkText(value: string): string {
  return htmlText(value.replace(/<(style|script)\b[^>]*>[\s\S]*?<\/\1>/gi, '').replace(/<\/(p|div|li|h[1-6])>/gi, '\n'));
}
export function talkHtml(items: TalkItem[], origin: string, title: string, expanded: boolean = true): string {
  const clean = (value: string): string => value.replace(/<(script|iframe|object|embed|form)\b[^>]*>[\s\S]*?<\/\1>/gi, '').replace(/<\/?(?:script|iframe|object|embed|form|base|meta)\b[^>]*>/gi, '').replace(/\s+on\w+\s*=\s*(?:"[^"]*"|'[^']*'|[^\s>]+)/gi, '');
  const render = (item: TalkItem): string => {
    const children = item.replies.map((reply) => render(reply)).join('');
    const reply = item.type === 'comment' && item.id ? '<p><a href="wikipedia-talk://reply/' + encodeURIComponent(item.id) + '">Reply to ' + escapeHtml(item.author || 'comment') + '</a></p>' : '';
    const content = clean(item.html) + clean(item.othercontent) + reply + children;
    return item.author ? '<details' + (expanded ? ' open' : '') + '><summary class="author">' + escapeHtml(item.author + ' · ' + item.timestamp) + '</summary><section>' + content + '</section></details>' : '<section>' + content + '</section>';
  };
  const content = items.map((item) => render(item)).join('');
  return '<!doctype html><html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><meta http-equiv="Content-Security-Policy" content="default-src \'none\'; img-src https://*.wikimedia.org https://*.wikipedia.org data:; style-src \'unsafe-inline\'; base-uri https://*.wikipedia.org; form-action \'none\'"><base href="' + escapeHtml(origin + '/wiki/' + encodeURIComponent(title)) + '"><style>body{font:16px/1.5 sans-serif;padding:12px;overflow-wrap:anywhere}section{padding:8px 0;border-bottom:1px solid #c8ccd1}details{margin-inline-start:12px;padding:10px 0}.author{font-weight:bold;cursor:pointer}img,table{max-width:100%;height:auto}a{color:#36c}</style></head><body dir="auto">' + content + '</body></html>';
}

export function normalizeTalk(item: TalkItem): TalkItem {
  return { type: item.type || '', level: item.level || 0, id: item.id || '', name: item.name || '', html: item.html || '',
    author: item.author || '', timestamp: item.timestamp || '', headingLevel: item.headingLevel || 0,
    placeholderHeading: item.placeholderHeading === true, replies: (item.replies || []).map((reply) => normalizeTalk(reply)), othercontent: item.othercontent || '' };
}

// Mirrors TalkTopicsViewModel's recursive search and six sorting modes.
export function talkReplies(item: TalkItem): TalkItem[] {
  const result: TalkItem[] = [];
  item.replies.forEach((reply) => { result.push(reply); result.push(...talkReplies(reply)); });
  return result;
}
export function talkVersion(item: TalkItem): string {
  return item.id + '|' + talkReplies(item).map((reply) => reply.timestamp).sort().slice(-1).join('');
}
function timestamp(value: string): number {
  const iso = /^\d{14}$/.test(value) ? value.slice(0, 4) + '-' + value.slice(4, 6) + '-' + value.slice(6, 8) + 'T' + value.slice(8, 10) + ':' + value.slice(10, 12) + ':' + value.slice(12, 14) + 'Z' : value;
  return Date.parse(iso) || 0;
}
export function talkTopics(items: TalkItem[], query: string, mode: number): TalkItem[] {
  const needle = query.trim().toLocaleLowerCase();
  const result = items.filter((item) => [item].concat(talkReplies(item)).some((entry) =>
    (talkText(entry.html) + ' ' + talkText(entry.othercontent) + ' ' + entry.author).toLocaleLowerCase().includes(needle)));
  result.sort((a, b) => {
    if (mode === 2 || mode === 3) return talkText(a.html).localeCompare(talkText(b.html)) * (mode === 2 ? -1 : 1);
    const first = mode < 2;
    const aa = first ? a.replies[0] : a.replies[a.replies.length - 1];
    const bb = first ? b.replies[0] : b.replies[b.replies.length - 1];
    return (timestamp(aa?.timestamp || '') - timestamp(bb?.timestamp || '')) * (mode % 2 === 0 ? -1 : 1);
  });
  const header = result.findIndex((item) => item.headingLevel === 0 && !item.author && !item.html && !!item.othercontent);
  if (header >= 0) result.unshift(result.splice(header, 1)[0]);
  return result.filter((item) => item.headingLevel !== 0 || !!item.author || !!item.html || !!item.replies.length || !!item.othercontent);
}
