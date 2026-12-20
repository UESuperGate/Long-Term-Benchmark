import { ReaderAppearance, bodyFont, darkTheme, resolvedTheme } from './Appearance';
import { ArticleDocument, WikiSection, escapeHtml, htmlText } from './WikiModel';
import { selectionTrackingScript } from './ReaderSelection';
import { referenceBackLinkFallbackScript } from './ReaderReferences';

export function canonicalResource(url:string):string {
  const plain=url.split('#')[0];
  if(!/^https:\/\/(?:upload|thumb)\.wikimedia\.org\//.test(plain))return plain;
  const query=plain.indexOf('?');if(query<0)return plain;
  const parameters=plain.substring(query+1).split('&').filter((part)=>!/^utm_(?:source|medium|campaign|term|content)=/i.test(part));
  return plain.substring(0,query)+(parameters.length?'?'+parameters.join('&'):'');
}
// Resource URLs are resolved without granting arbitrary article content filesystem access.
export function resolveResource(value: string, base: string): string {
  const text = value.replace(/&amp;/g, '&').trim();
  if (!text || text.startsWith('#') || /^(data|blob):/i.test(text)) return '';
  let result = text;
  if (text.startsWith('//')) result = 'https:' + text;
  else if (!/^[a-z][a-z0-9+.-]*:/i.test(text)) {
    const origin = /^https:\/\/[^/]+/.exec(base);
    if (!origin) return '';
    result = text.startsWith('/') ? origin[0] + text : base.substring(0, base.lastIndexOf('/') + 1) + text;
    const parts = result.split('/'); const normalized: string[] = [];
    parts.forEach((part, index) => { if (part === '..' && normalized.length > 3) normalized.pop(); else if (part !== '.' || index < 3) normalized.push(part); });
    result = normalized.join('/');
  }
  return canonicalResource(result);
}
export function trustedResource(url: string): boolean {
  return /^https:\/\/(?:[a-z0-9-]+\.wikipedia\.org|(?:upload|thumb|meta|commons)\.wikimedia\.org)\//.test(url);
}
export function attributes(tag: string): Record<string, string> {
  const result: Record<string, string> = {};
  const pattern = /([\w:-]+)\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s>]+))/g;
  let match: RegExpExecArray | null;
  while ((match = pattern.exec(tag)) !== null) result[match[1].toLowerCase()] = match[2] ?? match[3] ?? match[4];
  return result;
}
export function cssResources(css: string, base: string): string[] {
  const result: string[] = []; const pattern = /url\(\s*['"]?([^)'"\s]+)['"]?\s*\)|@import\s+['"]([^'"]+)['"]/gi;
  let match: RegExpExecArray | null;
  while ((match = pattern.exec(css)) !== null) { const url = resolveResource(match[1] || match[2], base); if (trustedResource(url) && !result.includes(url)) result.push(url); }
  return result;
}
export function articleResources(html: string, base: string): string[] {
  const result: string[] = []; const tags = /<(?:img|source|script|link|span|video|audio)\b[^>]*>/gi;
  let match: RegExpExecArray | null;
  while ((match = tags.exec(html)) !== null) {
    const a = attributes(match[0]);
    const streaming = /^<(?:video|audio)\b/i.test(match[0]) || /^<(?:source)\b/i.test(match[0]) && (/^(?:video|audio)\//i.test(a.type || '') || /\.(?:webm|og[gv]|mp4|mp3|flac|wav|opus)(?:\?|$)/i.test(a.src || ''));
    const candidates = streaming ? [a.poster] : [a.src, a['data-src'], a.poster];
    if (/^<link/i.test(match[0]) && (a.rel || '').split(/\s+/).includes('stylesheet')) candidates.push(a.href);
    // Retain every density candidate: the Web engine chooses using device density.
    (a.srcset || a['data-srcset'] || '').split(',').forEach((entry) => candidates.push(entry.trim().split(/\s+/)[0]));
    candidates.forEach((value) => { if (value) { const url = resolveResource(value, base); if (trustedResource(url) && !result.includes(url)) result.push(url); } });
  }
  // Inline style dependencies are part of the same document graph.
  cssResources(html, base).forEach((url) => { if (!result.includes(url)) result.push(url); });
  return result;
}
export function mobileSections(html: string): WikiSection[] {
  const sections: WikiSection[] = []; const pattern = sectionHeadingPattern();
  let match: RegExpExecArray | null;
  while ((match = pattern.exec(html)) !== null) {
    const id = headingId(match);
    const preceding=html.substring(0,match.index), sectionTags=/<section\b[^>]*\bdata-mw-section-id\s*=\s*["']([^"']+)["'][^>]*>/gi;
    let tag:RegExpExecArray|null,sectionId='';while((tag=sectionTags.exec(preceding))!==null)sectionId=tag[1];
    if (id) sections.push({ index: sectionId || String(sections.length + 1), line: htmlText(match[3]), anchor: id, level: match[1] });
  }
  return sections;
}
function sectionHeadingPattern(): RegExp {
  return /<h([2-6])\b([^>]*)>([\s\S]*?)<\/h\1>/gi;
}
function headingId(heading: RegExpExecArray): string {
  const nestedAnchor = /<span\b[^>]*\bid=[^>]+>/i.exec(heading[3]);
  return attributes(heading[2]).id || (nestedAnchor ? attributes(nestedAnchor[0]).id : '') || '';
}
export function sectionHasReferenceList(html: string, anchor: string): boolean {
  const headings = sectionHeadingPattern();
  let heading: RegExpExecArray | null;
  while ((heading = headings.exec(html)) !== null) {
    if (headingId(heading) !== anchor) continue;
    const start = headings.lastIndex;
    const nextHeading = headings.exec(html);
    const section = html.slice(start, nextHeading ? nextHeading.index : html.length);
    const listItems = /<li\b([^>]*)>/gi;
    let item: RegExpExecArray | null;
    while ((item = listItems.exec(section)) !== null) {
      if (/^cite_note(?:-|$)/i.test(attributes(item[1]).id || '')) return true;
    }
    return false;
  }
  return false;
}
export function scrollToAnchorScript(anchor: string): string {
  return '(function(){var a=' + JSON.stringify(anchor) + ';' +
    'var page=window.pcs&&window.pcs.c1&&window.pcs.c1.Page;' +
    'if(page&&typeof page.prepareForScrollToAnchor==="function"){page.prepareForScrollToAnchor(a,{highlight:true});return;}' +
    'var e=document.getElementById(a);if(e)e.scrollIntoView({block:"center"});})();';
}
export function expandForArticleFindScript(): string {
  return `(function () {
    var client = window.pcs && window.pcs.c1;
    var page = client && client.Page;
    if (page && typeof page.expandOrCollapseTables === 'function') page.expandOrCollapseTables(true);
    var sections = client && client.Sections;
    if (sections && typeof sections.setHidden === 'function') {
      document.querySelectorAll('.pcs-section-hideable-header').forEach(function (header) {
        var id = header.parentElement && header.parentElement.getAttribute('data-mw-section-id');
        if (id) sections.setHidden(id, false);
      });
    }
    document.querySelectorAll('details:not([open])').forEach(function (details) { details.open = true; });
  })();`;
}
export function returnToCitationNoteScript(anchor: string): string {
  return '(function(){var e=document.getElementById(' + JSON.stringify(anchor) + ');if(!e)return;' +
    'e.scrollIntoView({block:"center"});' +
    'if(typeof e.animate==="function")e.animate([{backgroundColor:"#fc3"},{backgroundColor:"rgba(255,204,51,0)"}],500);})();';
}
export function readerHtml(document: ArticleDocument, origin: string, theme: string, textScale: number, appearance:ReaderAppearance = {}): string {
  // Match Android: the Web component applies text zoom once; PCS stays at 100%.
  if(!Number.isFinite(textScale) || textScale<50 || textScale>200)throw new Error('Invalid reader text size');
  const settings = { platform: 'android', clientVersion: '50566-harmony', theme: resolvedTheme(theme,false), bodyFont:bodyFont(appearance.fontFamily || 'sans-serif'), dimImages:darkTheme(theme) && appearance.dimImages!==false,
    l10n: { tableInfobox: 'Quick facts', tableOther: 'More information', tableClose: 'Close' },
    margins: { top: '16px', bottom: '32px' }, leadImageHeight: document.summary?.thumbnail && appearance.loadImages!==false && !appearance.preview ? '180px' : '0px', areTablesInitiallyExpanded: appearance.preview===true || appearance.collapseTables===false,
    textSizeAdjustmentPercentage: '100%', loadImages: appearance.loadImages!==false, isEditable: appearance.readingFocus!==true, userGroups: [] };
  // PCS is the same public reader used by the pinned Android client. This bridge
  // exposes no native object or credentials. Citation payloads stay in a JS slot
  // (URL length cannot carry reference HTML); native ReferenceDialog opens from that.
  // Android JavaScriptActionHandler.setFooter: lastEdited, talkPage?, coordinate?, pageIssues, referenceList.
  const hasCoordinates = !!(document.page.coordinates?.length || document.summary?.coordinates);
  const footerItems = ['lastEdited', ...(document.summary?.namespace === 1 ? [] : ['talkPage']), ...(hasCoordinates ? ['coordinate'] : []), 'pageIssues', 'referenceList'];
  const footer={platform:'android',clientVersion:'50566-harmony',readMore:{itemCount:3,readMoreLazy:false,apiBaseURL:origin,langCode:document.page.language,fragment:'pcs-read-more'},menu:{items:footerItems,fragment:'pcs-menu',editedDaysAgo:Math.max(0,Math.floor((Date.now()-(Date.parse(document.summary?.timestamp || '') || Date.now()))/86400000))}};
  const script = 'window.wikiReaderEvent=function(e){location.href="wikipedia-reader://event/"+encodeURIComponent(JSON.stringify(e));};window.pcsClient={getSetupSettings:function(){return ' + JSON.stringify(JSON.stringify(settings)) + ';},onReceiveMessage:function(raw){var e=JSON.parse(raw),d=e.data||{};if(e.action==="link"){if(d.href)location.href=d.href;}else if(e.action==="reference"){window.__wikiReferencePayload=d;wikiReaderEvent({action:"reference"});}else if(e.action==="back_link"){window.__wikiBackLinkPayload=d;wikiReaderEvent({action:"back_link"});}else if(e.action==="scroll_to_anchor"&&d.rect){window.scrollBy(0,(d.rect.y===undefined?d.rect.top:d.rect.y)-innerHeight/3);}else if(e.action==="image"&&d.src){location.href="wikipedia-reader://image/"+encodeURIComponent(d.src);}else if(e.action==="image"||e.action==="media"){wikiReaderEvent({action:"media",title:d.title||"",href:d.href||""});}else if(e.action==="pronunciation"){wikiReaderEvent({action:"pronunciation",url:d.url||""});}else if(e.action==="edit_section"){wikiReaderEvent({action:e.action,sectionId:d.sectionId===null||d.sectionId===undefined?null:Number(d.sectionId)});}else if(e.action==="add_title_description"){wikiReaderEvent({action:e.action});}else if(e.action==="footer_item"){if(d.itemType==="pageIssues"){window.__wikiPageIssuesPayload=d.payload||[];}wikiReaderEvent({action:e.action,itemType:d.itemType});}else if(e.action==="view_license"||e.action==="view_in_browser"){wikiReaderEvent({action:e.action});}else if(e.action==="final_setup"&&!window.wikiFooterReady){window.wikiFooterReady=true;if(window.pcs&&pcs.c1&&pcs.c1.Footer)pcs.c1.Footer.add(' + JSON.stringify(footer) + ');}}};';
  const dark = 'html{color-scheme:'+(darkTheme(theme)?'dark':'light')+'}img,video{max-width:100%;height:auto}table{max-width:100%}';
  const injection = '<meta http-equiv="Content-Security-Policy" content="default-src https://*.wikipedia.org https://*.wikimedia.org data:; script-src https://*.wikipedia.org https://meta.wikimedia.org \'unsafe-inline\'; style-src https://*.wikipedia.org https://*.wikimedia.org \'unsafe-inline\'; object-src \'none\'; frame-src \'none\'; connect-src https://*.wikipedia.org https://*.wikimedia.org; form-action \'none\'"><script>' + selectionTrackingScript() + script + referenceBackLinkFallbackScript() + '</script><style>' + dark + '</style>';
  const language = escapeHtml(document.page.language || 'und');
  const direction = document.summary?.contentDirection === 'rtl' ? 'rtl' : document.summary?.contentDirection === 'ltr' ? 'ltr' : 'auto';
  if (document.format === 'mobile-html' && /<head\b[^>]*>/i.test(document.html)) {
    return document.html.replace(/<html\b[^>]*>/i, (tag) => {
      const root = attributes(tag);
      return tag.slice(0, -1) + (root.lang ? '' : ' lang="' + language + '"') +
        (root.dir ? '' : ' dir="' + direction + '"') + '>';
    }).replace(/<head\b[^>]*>/i, (head) => head + injection);
  }
  // The Action API and old offline records can supply only the article fragment.
  // Those documents need the same native bridge as a complete REST response.
  const title = escapeHtml(document.page.title);
  return '<!DOCTYPE html><html lang="' + language + '" dir="' + direction + '"><head>' + injection + '<title>' + title +
    '</title><meta name="viewport" content="width=device-width,initial-scale=1"><base href="' + escapeHtml(origin) +
    '/"></head><body><h1>' + title + '</h1>' + document.html + '</body></html>';
}
