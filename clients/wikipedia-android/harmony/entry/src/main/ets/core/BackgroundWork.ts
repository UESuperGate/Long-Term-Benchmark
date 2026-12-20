import { hasReadingSyncRecovery } from './ReadingSyncDemand';
import { LibraryState } from './WikiModel';
import { OfflineJob } from './Offline';
import { SavedDownloadIntent, retainedDownloadKeys } from './SavedDownloads';

export interface BackgroundOfflineState { jobs:OfflineJob[]; nextDownloadAt?:number; }

// Absolute durable deadlines are converted to OS-relative delays only at the
// scheduling boundary. Reading this plan never opens/mutates the writer queue.
export function nextBackgroundAttempt(library:LibraryState,offline:BackgroundOfflineState,intents:SavedDownloadIntent[],now:number,includeSync:boolean=true):number|null {
  const deadlines:number[]=[],retained=new Set<string>(retainedDownloadKeys(library.saved));
  offline.jobs.filter((job)=>retained.has(job.key) && (library.settings.downloadSaved || job.forcedSave===true)).forEach((job)=>{
    if(['queued','downloading','waiting'].includes(job.status) || job.status==='failed' && (job.nextAttempt || 0)>0){
      deadlines.push(Math.max(now,offline.nextDownloadAt || 0,job.nextAttempt || 0));
    }
  });
  {
    const queued=new Set<string>(offline.jobs.map((job)=>job.key));
    retained.forEach((key)=>{
      if(queued.has(key))return;
      const intent=intents.find((entry)=>entry.key===key);
      if((library.settings.downloadSaved || intent?.forcedSave===true) && (!intent || !intent.excluded && intent.attempts<5))deadlines.push(Math.max(now,intent?.nextAttempt || 0));
    });
  }
  // Only a durable explicit request is immediate. Failed data pending and
  // enabled account state never shorten a resource cooldown.
  if(includeSync && hasReadingSyncRecovery(library.readingSync))deadlines.push(now);
  return deadlines.length?Math.min(...deadlines):null;
}
export function hasForcedBackgroundWork(library:LibraryState,offline:BackgroundOfflineState,intents:SavedDownloadIntent[]):boolean {
  const retained=new Set<string>(retainedDownloadKeys(library.saved)),queued=new Set<string>(offline.jobs.map((job)=>job.key));
  return offline.jobs.some((job)=>retained.has(job.key) && job.forcedSave===true && (['queued','downloading','waiting'].includes(job.status) || job.status==='failed' && (job.nextAttempt || 0)>0)) ||
    intents.some((entry)=>retained.has(entry.key) && !queued.has(entry.key) && !entry.excluded && entry.forcedSave===true && entry.attempts<5);
}
