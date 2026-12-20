import { ActivityItem, WatchFilters, htmlText } from './WikiModel';

export function defaultWatchFilters(): WatchFilters {
  return { allRevisions:false, seen:'', bots:'', minor:'', users:'', types:['edit','new','log'] };
}
export function watchParameters(filters: WatchFilters): Record<string,string> {
  if (!['','unread','!unread'].includes(filters.seen) || !['','bot','!bot'].includes(filters.bots) ||
      !['','minor','!minor'].includes(filters.minor) || !['','anon','!anon'].includes(filters.users) ||
      filters.types.some((type) => !['edit','new','categorize','external','log'].includes(type))) throw new Error('Invalid watchlist filters');
  const params: Record<string,string> = { wlshow:[filters.seen,filters.bots,filters.minor,filters.users].filter((value) => !!value).join('|'), wltype:filters.types.join('|') };
  if (filters.allRevisions) params.wlallrev = '1';
  return params;
}
export function filterActivity(items: ActivityItem[], query: string): ActivityItem[] {
  const needle = query.trim().toLocaleLowerCase();
  return items.filter((item) => (item.title + ' ' + item.user + ' ' + activitySummary(item)).toLocaleLowerCase().includes(needle));
}
export function activityIsLog(item:ActivityItem):boolean {return !!item.logtype || item.type==='log';}
export function activityLogLabel(item:ActivityItem):string {
  if(item.logtype==='move')return 'Moved';
  if(item.logtype==='protect')return 'Protected';
  if(item.logtype==='delete')return 'Deleted';
  return '';
}
export function activitySummary(item:ActivityItem):string {
  if(activityIsLog(item)&&!activityLogLabel(item)&&item.logdisplay)return htmlText(item.logdisplay);
  return htmlText(item.parsedcomment || item.comment || '') || 'Empty edit summary';
}
export function activityIdentity(item:ActivityItem):string {return item.title+':'+item.timestamp+':'+item.revid+':'+(item.logid||0)+':'+(item.type||'');}
// Android UserContribFilterActivity.NAMESPACE_LIST. No exclusion means all
// server namespaces; excluding all four means no results, not all namespaces.
export function contributionNamespaces(excluded:number[]):string|null {
  if(excluded.some(value=>![0,1,2,3].includes(value)))throw new Error('Invalid contribution namespace filter');
  if(!excluded.length)return '';
  const included=[0,1,2,3].filter(value=>!excluded.includes(value));return included.length?included.join('|'):null;
}
