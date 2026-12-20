import { htmlText } from './WikiModel';

// Android PageReferences / ReferenceDialog payload shape from PCS.
export interface PageReference {
  id: string;
  href: string;
  text: string;
  html: string;
}

function tagAttributes(tag: string): Record<string, string> {
  const result: Record<string, string> = {};
  const pattern = /([\w:-]+)\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s>]+))/g;
  let match: RegExpExecArray | null;
  while ((match = pattern.exec(tag)) !== null) result[match[1].toLowerCase()] = match[2] ?? match[3] ?? match[4];
  return result;
}

export function sanitizeReferenceHtml(html: string): string {
  return (html || '')
    .replace(/<(?:script|iframe|object|embed)\b[^>]*>[\s\S]*?<\/(?:script|iframe|object|embed)>/gi, '')
    .replace(/\son\w+\s*=\s*(?:"[^"]*"|'[^']*'|[^\s>]+)/gi, '')
    .replace(/\s(?:href|src)\s*=\s*(?:"\s*(?:javascript|file):[^"]*"|'\s*(?:javascript|file):[^']*'|(?:javascript|file):[^\s>]+)/gi, '');
}

export function referenceLabel(item: PageReference, index: number): string {
  const raw = (item.text || '').replace(/[\[\]]/g, '').trim();
  if (raw) return raw.endsWith('.') ? raw : raw + '.';
  return String(index + 1) + '.';
}

export function referenceBody(item: PageReference): string {
  const plain = htmlText(sanitizeReferenceHtml(item.html || ''))
    .replace(/&nbsp;/gi, ' ')
    .replace(/&#160;/g, ' ')
    .replace(/\s+/g, ' ')
    .trim();
  if (plain) return plain;
  const links: string[] = [];
  const pattern = /<a\b[^>]*\bhref\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s>]+))/gi;
  let match: RegExpExecArray | null;
  while ((match = pattern.exec(item.html || '')) !== null) {
    const href = (match[1] || match[2] || match[3] || '').trim();
    if (href) links.push(href);
  }
  return links.map((href, index) => '[' + String(index + 1) + '] ' + href).join(' ');
}

export function pageReferences(html: string): PageReference[] {
  const result: PageReference[] = [];
  const pattern = /<li\b([^>]*)>([\s\S]*?)<\/li>/gi;
  let match: RegExpExecArray | null;
  while ((match = pattern.exec(html)) !== null) {
    const attrs = tagAttributes(match[1]);
    const id = attrs.id || '';
    if (!/^cite_note/i.test(id)) continue;
    const inner = match[2];
    const textMatch = /class=["'][^"']*mw-cite-backlink[^"']*["'][\s\S]*?<a\b[^>]*>([\s\S]*?)<\/a>/i.exec(inner)
      || /<a\b[^>]*>(\[[^\]]+\])<\/a>/i.exec(inner);
    const htmlMatch = /class=["'][^"']*reference-text[^"']*["'][^>]*>([\s\S]*)$/i.exec(inner);
    const body = htmlMatch ? htmlMatch[1] : inner.replace(/class=["'][^"']*mw-cite-backlink[^"']*["'][\s\S]*?(?=<span\b|<\/li>|$)/i, '');
    result.push({
      id,
      href: '#' + id,
      text: htmlText(textMatch ? textMatch[1] : String(result.length + 1)),
      html: sanitizeReferenceHtml(body),
    });
  }
  return result;
}

export function parseReferencePayload(raw: string): { selectedIndex: number; referencesGroup: PageReference[] } | null {
  if (!raw || raw === 'null') return null;
  const data = JSON.parse(raw) as { selectedIndex?: number; referencesGroup?: PageReference[] };
  const group = Array.isArray(data.referencesGroup) ? data.referencesGroup.filter((item) => item && typeof item.html === 'string') : [];
  if (!group.length) return null;
  const selected = Number.isInteger(data.selectedIndex) ? Math.max(0, Math.min(data.selectedIndex as number, group.length - 1)) : 0;
  return {
    selectedIndex: selected,
    referencesGroup: group.map((item) => ({
      id: typeof item.id === 'string' ? item.id : '',
      href: typeof item.href === 'string' ? item.href : '',
      text: typeof item.text === 'string' ? item.text : '',
      html: sanitizeReferenceHtml(item.html || ''),
    })),
  };
}

export function readReferencePayloadScript(): string {
  return '(function(){try{return JSON.stringify(window.__wikiReferencePayload||null);}catch(e){return "null";}})()';
}

export interface ReferenceBackLinks {
  referenceId: string;
  referenceText: string;
  anchors: string[];
}

export function referenceBackLinks(raw: string): ReferenceBackLinks | null {
  if (!raw || raw === 'null') return null;
  const data = JSON.parse(raw) as { referenceId?: string; referenceText?: string; backLinks?: { id?: string }[] };
  if (typeof data.referenceId !== 'string' || !data.referenceId || !Array.isArray(data.backLinks)) return null;
  const anchors: string[] = [];
  for (const link of data.backLinks) {
    if (typeof link?.id === 'string' && link.id) anchors.push(link.id);
  }
  if (!anchors.length) return null;
  return { referenceId: data.referenceId, referenceText: typeof data.referenceText === 'string' ? data.referenceText : '', anchors };
}

export function readReferenceBackLinksScript(): string {
  return '(function(){try{var p=window.__wikiBackLinkPayload;window.__wikiBackLinkPayload=null;return JSON.stringify(p||null);}catch(e){return "null";}})()';
}

export function referenceBackLinkFallbackScript(): string {
  return `document.addEventListener('click',function(event){
    if(window.pcs&&window.pcs.c1)return;
    var legacy='.mw-cite-backlink a[href*="#cite_ref"]';
    var selector='a.pcs-ref-back-link[pcs-back-links],'+legacy;
    var link=event.target.closest&&event.target.closest(selector);
    var note=link&&link.closest('[id^="cite_note"]');
    if(!note)return;
    var hrefs;
    var recorded=link.getAttribute('pcs-back-links');
    if(recorded){
      try{hrefs=JSON.parse(recorded);}catch(error){return;}
      if(!Array.isArray(hrefs))return;
    }else{
      hrefs=Array.from(note.querySelectorAll(legacy)).map(function(entry){return entry.getAttribute('href');});
    }
    var links=hrefs.filter(function(href){return typeof href==='string'&&href.indexOf('#cite_ref')>=0;}).map(function(href){
      var id=href.slice(href.indexOf('#')+1);
      try{id=decodeURIComponent(id);}catch(error){}
      return {id:id};
    }).filter(function(entry){return document.getElementById(entry.id)!==null;});
    if(!links.length)return;
    var citation=document.getElementById(links[0].id).querySelector('a');
    var label=recorded?link:citation;
    window.__wikiBackLinkPayload={referenceId:note.id,referenceText:label?label.textContent.trim():'',backLinks:links};
    event.preventDefault();
    wikiReaderEvent({action:'back_link'});
  });`;
}
