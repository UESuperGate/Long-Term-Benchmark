import { readingSyncHasWork } from './ReadingSyncDemand';
import { Library } from './Library';
import { ReadingListApi, ReadingListError, RemoteList, RemoteEntry, remoteArticle } from './ReadingListApi';
import { LibraryState, SavedPage, pageKey } from './WikiModel';

// Same pull-then-push ordering as Android ReadingListSyncAdapter. Every remote
// acknowledgement is persisted separately; the cursor advances only on success.
export class ReadingListSync {
  private running:boolean=false;
  private generation:number=0;
  constructor(private library:Library, private remote:ReadingListApi) {}
  async run(owner:string, token:string, force:boolean=false, refreshToken?:()=>Promise<string>): Promise<void> {
    if(this.running)throw new Error('Reading-list sync is already running');this.running=true;
    this.generation=this.library.snapshot().readingSyncGeneration || 0;
    try {
      try {
        try { await this.synchronize(owner,token,force); }
        catch(error){
          if(error instanceof ReadingListError && error.is('notloggedin') && refreshToken){
            // All three frozen adapters call manualSync before clearing
            // IN_PROGRESS, so that automatic retry is suppressed. Preserve the
            // pending work for a later user refresh instead of improving this
            // release's behaviour. The CSRF/login bridge still gets refreshed.
            this.assertCurrent(owner);
            await refreshToken();
            this.assertCurrent(owner);
          }
          throw error as Error;
        }
      } catch(error){
        // A late response belongs to the account that began this run. Apply
        // recovery through the same owner guard as successful acknowledgements,
        // including errors returned by the forced duplicate-recovery pass.
        if(error instanceof ReadingListError && error.is('not-set-up')){
          await this.mutation(owner,(state)=>{if(state.readingSync)state.readingSync.enabled=false;});
        }
        throw error as Error;
      }
    } finally { this.running=false; }
  }
  private mutation(owner:string, change:(state:LibraryState)=>void):Promise<void> {
    return this.library.syncMutation(owner,change,this.generation);
  }
  private assertCurrent(owner:string):void {
    const state=this.library.snapshot();
    if(!readingSyncHasWork(state.readingSync) || state.readingSync?.owner!==owner || (state.readingSyncGeneration || 0)!==this.generation)throw new Error('Reading-list sync account or session changed');
  }
  private acknowledgeDeleteError(error: Error): boolean {
    // Mirrors ReadingListSyncAdapter in 50566 and task 04's frozen base/final.
    return error instanceof ReadingListError && (error.status === 400 || error.status === 405);
  }
  private async synchronize(owner:string, token:string, force:boolean): Promise<void> {
    const snapshot=this.library.snapshot(),config=snapshot.readingSync;
    if((snapshot.readingSyncGeneration || 0)!==this.generation)throw new Error('Reading-list sync session changed');
    if(!config || !readingSyncHasWork(config) || config.owner!==owner)throw new Error('Sign in with the reading-list sync account');
    if(config.teardownPending){
      await this.library.prepareReadingTeardown(owner,this.generation);await this.remote.teardown(token);
      await this.mutation(owner,(state)=>{if(state.readingSync)state.readingSync.teardownPending=false;});return;
    }
    this.remote.firstDate='';
    if(config.setupPending){await this.remote.setup(token);await this.mutation(owner,(state)=>{if(state.readingSync)state.readingSync.setupPending=false;});force=true;}
    let full=force || !config.cursor, lists:RemoteList[]=[], entries:RemoteEntry[]=[];
    if(!full){
      try{const changes=await this.remote.changes(config.cursor);lists=changes.lists || [];entries=changes.entries || [];}
      catch(error){if(error instanceof ReadingListError && error.is('too-old'))full=true;else throw error as Error;}
      const local=this.library.snapshot();
      if(entries.some((entry)=>!local.lists.some((list)=>list.remoteId===entry.listId) && !lists.some((list)=>list.id===entry.listId)))full=true;
    }
    if(full){this.assertCurrent(owner);lists=await this.remote.lists();entries=[];for(const list of lists){if(!list.deleted){this.assertCurrent(owner);const pages=await this.remote.entries(list.id);pages.forEach((page)=>page.listId=list.id);entries.push(...pages);}}}
    // Reject unsupported projects before applying a partial remote snapshot.
    entries.filter((entry)=>!entry.deleted).forEach((entry)=>remoteArticle(entry));
    await this.mutation(owner,(state)=>this.merge(state,lists,entries));
    const deletion=this.library.snapshot().readingSync;
    for(const listId of deletion?.deletedLists || []){
      this.assertCurrent(owner);
      try{await this.remote.deleteList(token,listId);}catch(error){if(!this.acknowledgeDeleteError(error as Error))throw error as Error;}
      await this.mutation(owner,(state)=>{if(state.readingSync){state.readingSync.deletedLists=state.readingSync.deletedLists.filter((id)=>id!==listId);state.readingSync.deletedEntries=state.readingSync.deletedEntries.filter((entry)=>entry.listId!==listId);}});
    }
    for(const entry of this.library.snapshot().readingSync?.deletedEntries || []){
      this.assertCurrent(owner);
      try{await this.remote.deleteEntry(token,entry.listId,entry.entryId);}catch(error){if(!this.acknowledgeDeleteError(error as Error))throw error as Error;}
      await this.mutation(owner,(state)=>{if(state.readingSync)state.readingSync.deletedEntries=state.readingSync.deletedEntries.filter((value)=>value.listId!==entry.listId || value.entryId!==entry.entryId);});
    }
    for(const list of this.library.snapshot().lists){
      this.assertCurrent(owner);
      if(list.id===0)continue;
      if(list.remoteId && !list.dirty)continue;
      const remoteId=list.remoteId || await this.remote.create(token,list.title,list.description);
      if(list.remoteId)await this.remote.update(token,remoteId,list.title,list.description);
      await this.mutation(owner,(state)=>{
        const current=state.lists.find((item)=>item.id===list.id);
        if(!current){if(state.readingSync && !state.readingSync.deletedLists.includes(remoteId))state.readingSync.deletedLists.push(remoteId);return;}
        current.remoteId=remoteId;current.dirty=current.title!==list.title || current.description!==list.description;
      });
    }
    for(const list of this.library.snapshot().lists){
      this.assertCurrent(owner);
      const pending=this.library.snapshot().saved.filter((entry)=>entry.listId===list.id && !entry.remoteId);
      if(pending.length && !list.remoteId)throw new Error('The server default reading list is unavailable');
      for(let offset=0;offset<pending.length;offset+=50){
        this.assertCurrent(owner);
        const batch=pending.slice(offset,offset+50), remoteId=list.remoteId || 0;
        try {
          const ids=await this.remote.add(token,remoteId,batch.map((entry)=>entry.page));
          await this.acknowledgeEntries(owner,list.id,remoteId,batch,ids);
        } catch(error) {
          if(!(error instanceof ReadingListError))throw error as Error;
          if(error.is('entry-limit'))continue;
          if(!error.is('no-such-project'))throw error;
          // Android retries an ambiguous project failure one page at a time.
          // Only the malformed page receives the same Int.MAX_VALUE sentinel;
          // valid neighbours and their individual acknowledgements survive.
          for(const entry of batch){
            this.assertCurrent(owner);
            try {
              const ids=await this.remote.add(token,remoteId,[entry.page]);
              await this.acknowledgeEntries(owner,list.id,remoteId,[entry],ids);
            }catch(singleError){
              if(!(singleError instanceof ReadingListError))throw singleError as Error;
              if(singleError.is('entry-limit'))continue;
              if(!singleError.is('no-such-project'))throw singleError;
              await this.acknowledgeEntries(owner,list.id,remoteId,[entry],[2147483647]);
            }
          }
        }
      }
    }
    await this.mutation(owner,(state)=>{if(state.readingSync)state.readingSync.cursor=this.remote.firstDate || '';});
  }
  private acknowledgeEntries(owner:string,localListId:number,remoteListId:number,batch:SavedPage[],ids:number[]):Promise<void>{
    return this.mutation(owner,(state)=>batch.forEach((entry,index)=>{
      const current=state.saved.find((value)=>value.listId===localListId && pageKey(value.page)===pageKey(entry.page) && value.added===entry.added);
      if(current)current.remoteId=ids[index];
      else if(state.readingSync)state.readingSync.deletedEntries.push({listId:remoteListId,entryId:ids[index]});
    }));
  }
  private merge(state:LibraryState, lists:RemoteList[], entries:RemoteEntry[]): void {
    const sync=state.readingSync;if(!sync)throw new Error('Reading-list sync is disabled');
    for(const remote of lists){
      if(sync.deletedLists.includes(remote.id))continue;
      let list=remote.default ? state.lists.find((item)=>item.id===0) : state.lists.find((item)=>item.remoteId===remote.id);
      if(!list && !remote.deleted)list=state.lists.find((item)=>item.id!==0 && item.title.normalize('NFC')===remote.name.normalize('NFC'));
      if(remote.deleted){if(list && list.id!==0){const localId=list.id;state.lists=state.lists.filter((item)=>item.id!==localId);state.saved=state.saved.filter((entry)=>entry.listId!==localId);}continue;}
      if(!list){list={id:state.nextListId++,title:remote.name.normalize('NFC'),description:(remote.description || '').normalize('NFC'),modified:Date.now()};state.lists.push(list);}
      const changed=list.remoteId!==remote.id || list.id!==0 && (list.title!==remote.name.normalize('NFC') || list.description!==(remote.description || '').normalize('NFC'));
      list.remoteId=remote.id;
      if(list.id!==0){list.title=remote.name.normalize('NFC');list.description=(remote.description || '').normalize('NFC');}
      if(changed)list.dirty=false;
    }
    for(const remote of entries){
      if(sync.deletedLists.includes(remote.listId) || sync.deletedEntries.some((entry)=>entry.listId===remote.listId && entry.entryId===remote.id))continue;
      const list=state.lists.find((item)=>item.remoteId===remote.listId);if(!list)continue;
      const page=remoteArticle(remote), key=pageKey(page), current=state.saved.find((entry)=>entry.listId===list.id && pageKey(entry.page)===key);
      if(remote.deleted){state.saved=state.saved.filter((entry)=>entry.listId!==list.id || pageKey(entry.page)!==key);continue;}
      if(current)current.remoteId=remote.id;
      else state.saved.push({listId:list.id,page,added:Date.now(),modified:Date.now(),offline:false,remoteId:remote.id});
    }
  }
}
