import { HttpReply } from './WordPress';

export interface CloudIdentity { id:string; username:string; displayName:string; email:string; }
export interface CloudManagedSite { id:string; name:string; url:string; gmtOffset:string; }
interface AccountReply { ID?:number|string; username?:string; display_name?:string; email?:string; }
interface SiteReply { ID?:number|string; name?:string; URL?:string; options?:{gmt_offset?:string|number}; }
interface SitesReply { sites?:SiteReply[]; }

function identifier(value:number|string|undefined):string {
  if((typeof value!=='number'&&typeof value!=='string')||!/^\d+$/.test(String(value))||!Number.isSafeInteger(Number(value))||Number(value)<=0)throw new Error('Invalid cloud account identifier');
  return String(Number(value));
}
export function decodeCloudIdentity(reply:HttpReply):CloudIdentity {
  if(reply.status<200||reply.status>=300)throw new Error('Could not load your account');
  const source=JSON.parse(reply.body) as AccountReply;
  if(!source||typeof source.username!=='string'||!source.username.trim())throw new Error('Invalid cloud account response');
  return {id:identifier(source.ID),username:source.username,
    displayName:typeof source.display_name==='string'&&source.display_name?source.display_name:source.username,
    email:typeof source.email==='string'?source.email:''};
}
export function decodeCloudSites(reply:HttpReply):CloudManagedSite[] {
  if(reply.status<200||reply.status>=300)throw new Error('Could not load your sites');
  const source=JSON.parse(reply.body) as SitesReply;
  if(!source||!Array.isArray(source.sites))throw new Error('Invalid cloud sites response');
  return source.sites.map((site:SiteReply)=>{
    if(!site)throw new Error('Invalid cloud site response');
    const url=typeof site.URL==='string'?site.URL:'';
    const name=typeof site.name==='string'&&site.name?site.name:url;
    const offset=site.options?.gmt_offset;
    return {id:identifier(site.ID),name:name||'Untitled site',url,
      gmtOffset:typeof offset==='string'||typeof offset==='number'?String(offset):'0'};
  });
}

// Mirrors SiteUtils.getNormalizedTimezone's numeric gmt_offset normalization,
// then StatsUtils' yyyy-MM-dd. Unknown formats fall back to GMT as Java does.
export function statsDateForSite(now:number,gmtOffset:string):string {
  const parts=/^([+-]?)(\d{1,2})(?:\.(\d+))?$/.exec(gmtOffset);
  let minutes=0;
  if(parts&&Number(parts[2])<=23){
    const fractions:Record<string,number>={'5':30,'75':45,'25':15};
    minutes=(Number(parts[2])*60+(fractions[parts[3]]||0))*(parts[1]==='-'?-1:1);
  }
  return new Date(now+minutes*60000).toISOString().slice(0,10);
}
