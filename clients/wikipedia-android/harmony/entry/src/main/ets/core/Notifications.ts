import { htmlText } from './WikiModel';
export interface NotificationLink {url:string;label:string;}
interface RawLink {url?:string;label?:string;}
interface RawLinks {primary?:RawLink|boolean;secondary?:RawLink[];}
interface RawContents {header?:string;body?:string;links?:RawLinks;}
export interface RawNotification {id:string|number;wiki?:string;read?:string;category?:string;type?:string;revid?:number;title?:{full?:string;};agent?:{name?:string;};timestamp?:{utciso8601?:string;};'*'?:RawContents;}
export interface NotificationItem {id:string;wiki:string;read:boolean;category:string;type:string;title:string;header:string;body:string;agent:string;timestamp:string;links:NotificationLink[];}
export interface NotificationBatch {items:NotificationItem[];continuation:string;}
export interface RawNotifications {list?:RawNotification[];continue?:string;}
export function notificationItem(raw:RawNotification):NotificationItem {
  const id=String(raw.id);if(!/^\d+$/.test(id))throw new Error('Invalid notification identity');
  const content=raw['*'],links:NotificationLink[]=[];
  const primary=content?.links?.primary;
  const candidates:RawLink[]=primary && typeof primary!=='boolean'?[primary]:[];
  candidates.push(...(content?.links?.secondary || []));
  candidates.forEach(link=>{const url=(link.url || '').replace(/^\/\//,'https://');if(/^https?:\/\//.test(url))links.push({url,label:htmlText(link.label || 'Open notification')});});
  return {id,wiki:raw.wiki || '',read:!!raw.read,category:raw.category || '',type:raw.type || '',title:raw.title?.full || '',header:htmlText(content?.header || ''),body:htmlText(content?.body || ''),agent:raw.agent?.name || '',timestamp:raw.timestamp?.utciso8601 || '',links};
}
export function notificationKey(item:NotificationItem):string{return item.wiki+':'+item.id;}
export function notificationRead(item:NotificationItem,read:boolean):NotificationItem{return {...item,read};}
export function mergeNotifications(existing:NotificationItem[],incoming:NotificationItem[]):NotificationItem[]{
  const result=existing.slice();incoming.forEach(item=>{const at=result.findIndex(old=>notificationKey(old)===notificationKey(item));if(at>=0)result[at]=item;else result.push(item);});
  return result.sort((a,b)=>b.timestamp.localeCompare(a.timestamp));
}
export interface NotificationFilters {wikis:string[];excludedWikis:string[];excludedTypes:string[];}
export interface NotificationCategory {id:string;label:string;}
export const notificationCategories:NotificationCategory[]=[{id:'edit-user-talk',label:'Talk page messages'},{id:'mention',label:'Mentions'},{id:'emailuser',label:'Emails'},{id:'reverted',label:'Reverted edits'},{id:'user-rights',label:'User rights'},{id:'edit-thank',label:'Thanks'},{id:'thank-you-edit',label:'Editing milestones'},{id:'login-fail',label:'Failed logins'},{id:'system',label:'System notices'},{id:'article-linked',label:'Page links'}];
export function filterNotifications(items:NotificationItem[],query:string,unread:boolean,mentions:boolean,filters?:NotificationFilters):NotificationItem[]{
  const term=query.trim().toLocaleLowerCase();
  const included=filters?filters.wikis.filter(wiki=>!filters.excludedWikis.includes(wiki)).map(wiki=>wiki.split('-')[0]):[];
  const restrictWikis=!!filters&&included.length!==filters.wikis.length;
  return items.filter(item=>(!unread || !item.read) && (!mentions || ['mention','edit-user-talk','emailuser','user-rights','reverted'].some(category=>item.category.startsWith(category))) &&
    (!filters || !filters.excludedTypes.some(category=>item.category.startsWith(category))) &&
    (!restrictWikis || included.includes(item.wiki.split('wiki')[0].replace(/_/g,'-'))) &&
    (!term || [item.title,item.header,item.body,...item.links.map(link=>link.label)].some(text=>text.toLocaleLowerCase().includes(term))));
}
