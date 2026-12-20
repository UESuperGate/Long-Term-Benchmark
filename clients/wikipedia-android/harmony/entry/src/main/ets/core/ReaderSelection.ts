import { PageRef, languageHost, normalizedTitle } from './WikiModel';

export interface ReaderSelection { text:string; section:number; endSection:number; description:boolean; }
export function parseSelection(raw:string):ReaderSelection {
  let value=JSON.parse(raw) as ReaderSelection|string;
  // ArkWeb returns a JSON-encoded JavaScript string on some engine versions.
  if(typeof value==='string')value=JSON.parse(value) as ReaderSelection;
  if(!value || typeof value.text!=='string' || !value.text.trim() || value.text.length>50000 || !Number.isInteger(value.section) || !Number.isInteger(value.endSection) || typeof value.description!=='boolean')throw new Error('Select text in the article first');
  return value;
}
export function selectionSection(value:ReaderSelection):number {
  if(value.description)throw new Error('Use the article description editor for this selection');
  if(value.section<0 || value.section!==value.endSection)throw new Error('Select text within a single article section');
  return value.section;
}
export function articleUrl(page:PageRef):string {
  return 'https://'+languageHost(page.language)+'.wikipedia.org/wiki/'+encodeURIComponent(normalizedTitle(page.title).replace(/ /g,'_'))+'?variant='+encodeURIComponent(page.language);
}
export function quotedArticle(page:PageRef,text:string):string {return (text.trim()?'“'+text.trim()+'”\n\n':'')+page.title+'\n'+articleUrl(page);}
// Store the last nonempty DOM range because the native menu can collapse it
// before its callback executes. A new reader document has its own cache.
export function selectionTrackingScript():string {
  return 'window.wikiSelection=null;document.addEventListener("selectionchange",function(){var s=window.getSelection();if(!s||s.isCollapsed||!s.rangeCount)return;var r=s.getRangeAt(0);function element(n){return n.nodeType===1?n:n.parentElement;}function section(n){var e=element(n),p=e&&e.closest("section[data-mw-section-id]");return p&&/^\\d+$/.test(p.dataset.mwSectionId)?Number(p.dataset.mwSectionId):-1;}var e=element(r.startContainer);window.wikiSelection={text:s.toString(),section:section(r.startContainer),endSection:section(r.endContainer),description:!!(e&&e.closest("#pcs-edit-section-title-description"))};});';
}
export function readSelectionScript():string {return 'JSON.stringify(window.wikiSelection)';}
