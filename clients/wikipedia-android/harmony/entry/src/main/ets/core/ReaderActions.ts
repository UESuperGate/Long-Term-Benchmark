import { ArticleDocument, WikiSection } from './WikiModel';

export interface ReaderEvent { action:string; sectionId?:number; itemType?:string; title?:string; href?:string; url?:string; }
export function readerEvent(url:string):ReaderEvent|null {
  const prefix='wikipedia-reader://event/';if(!url.startsWith(prefix))return null;
  const event=JSON.parse(decodeURIComponent(url.substring(prefix.length))) as ReaderEvent;
  if(!event || !['edit_section','add_title_description','footer_item','view_license','view_in_browser','media','pronunciation','reference','back_link'].includes(event.action))throw new Error('Unsupported reader action');
  if(event.action==='edit_section' && (!Number.isInteger(event.sectionId) || (event.sectionId as number)<0))throw new Error('Invalid section');
  if(event.itemType!==undefined && typeof event.itemType!=='string')throw new Error('Invalid reader item');
  if(event.title!==undefined && typeof event.title!=='string')throw new Error('Invalid media title');
  if(event.href!==undefined && typeof event.href!=='string')throw new Error('Invalid media URL');
  if(event.action==='pronunciation' && typeof event.url!=='string')throw new Error('Invalid pronunciation URL');
  return event;
}
export function editingSection(document:ArticleDocument,readerSection:number,serverSections:WikiSection[]):string {
  if(readerSection===0)return '0';
  const section=document.sections.find((item)=>item.index===String(readerSection));
  const actual=section?serverSections.find((item)=>item.anchor===section.anchor):undefined;
  if(!actual || !/^\d+$/.test(actual.index))throw new Error('This section must be edited at its source page');
  return actual.index;
}
