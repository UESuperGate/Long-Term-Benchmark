import { requestReadingSync, claimReadingSync, readingSyncHasWork } from './ReadingSyncDemand';
import { BrowserTab, Article, Draft, HistoryPage, LibraryState, PageRef, ReadingList, SavedPage, Settings, StateStorage, pageKey, titleSort, validLanguage, articleDisplayTitle } from './WikiModel';
import { TalkTemplate } from './WikiModel';
import { WatchFilters } from './WikiModel';
import { watchParameters, contributionNamespaces } from './Activity';
import { FeedPreference, validateFeedPreferences } from './Feed';
import { parseReadingLists } from './ReadingListFiles';
import { DescriptionDraft } from './Descriptions';
import { cloneDonationReminderConfig, defaultDonationReminderConfig, DonationReminderConfig } from './Donate';
import { PageImageRecord, PageImageStore } from './PageImages';

function initialState(): LibraryState {
  return { schema: 1, onboardingComplete:false, nextListId: 1, lists: [{ id: 0, title: 'Saved', description: '', modified: 0 }], saved: [], history: [], pageReadingSeconds:{}, drafts: [], tabs: [], activeTab: 0, nextTabId: 1,
    settings: { language: 'en', theme: 'system', textScale: 100, downloadSaved: true } };
}
function clone(state: LibraryState): LibraryState { return JSON.parse(JSON.stringify(state)) as LibraryState; }

export class Library {
  private state: LibraryState = initialState();
  private writes: Promise<void> = Promise.resolve();
  // Every committed local change still refreshes UI. Only user changes to
  // collections/memberships notify the separate remote-sync scheduler.
  constructor(private storage: StateStorage, private now: () => number = () => Date.now(), private changed:()=>void = ()=>{}, private readingListsChanged:()=>void = ()=>{}) {}
  async open(): Promise<void> {
    const text = await this.storage.read();
    if (!text) { await this.storage.write(JSON.stringify(this.state)); return; }
    const value = JSON.parse(text) as LibraryState;
    if (value.schema !== 1 || !Array.isArray(value.lists) || !Array.isArray(value.saved) || !Array.isArray(value.history) || !Array.isArray(value.drafts) || !value.settings || !value.lists.some((list) => list.id === 0)) {
      throw new Error('Library data needs recovery; existing data has not been overwritten');
    }
    validLanguage(value.settings.language);
    // Existing shared-client libraries predate the introduction. Do not interrupt their upgrades.
    if(value.onboardingComplete===undefined)value.onboardingComplete=true;
    // Additive upgrade from the first shared-client development build.
    if (!value.tabs) { value.tabs = []; value.activeTab = 0; value.nextTabId = 1; }
    if(!value.pageReadingSeconds){
      value.pageReadingSeconds={};
      value.history.forEach((entry)=>{if(value.pageReadingSeconds){const key=pageKey(entry.page);value.pageReadingSeconds[key]=Math.max(value.pageReadingSeconds[key] || 0,entry.timeSpentSec || 0);}});
    }
    value.lists.forEach((list) => { if (list.id === 0 && list.title === 'Saved articles') list.title = 'Saved'; });
    this.state = value;
  }
  snapshot(): LibraryState { return clone(this.state); }
  async saveDescriptionDraft(draft:DescriptionDraft):Promise<void> {
    validLanguage(draft.language);const copy:DescriptionDraft={language:draft.language,title:draft.title,text:draft.text,original:draft.original,comment:draft.comment,modified:draft.modified};
    return this.mutate((state)=>{state.descriptionDrafts=(state.descriptionDrafts||[]).filter((old)=>pageKey(old)!==pageKey(copy));state.descriptionDrafts.push(copy);});
  }
  async removeDescriptionDraft(page:PageRef):Promise<void> {return this.mutate((state)=>{state.descriptionDrafts=(state.descriptionDrafts||[]).filter((old)=>pageKey(old)!==pageKey(page));});}
  async flush(): Promise<void> { await this.writes; }
  async completeOnboarding():Promise<void> {return this.mutate((state)=>{state.onboardingComplete=true;});}
  async initialLanguages(codes:string[]):Promise<void> {
    const valid=codes.map((code)=>validLanguage(code));if(!valid.length)throw new Error('Keep at least one Wikipedia language');
    return this.mutate((state)=>{if(state.onboardingComplete===false && !state.settings.appLanguages){state.settings.appLanguages=valid.filter((code,index)=>valid.indexOf(code)===index);state.settings.language=valid[0];}});
  }
  async enableReadingSync(owner:string, language:string): Promise<void> {
    if(!owner.trim())throw new Error('Sign in to enable reading-list sync');validLanguage(language);
    return this.mutate((state)=>{
      state.readingSyncGeneration=(state.readingSyncGeneration || 0)+1;
      if(state.readingSync?.owner!==owner){
        state.lists.forEach((list)=>{list.remoteId=0;list.dirty=true;});state.saved.forEach((page)=>page.remoteId=0);
        state.readingSync={enabled:true,owner,language,cursor:'',setupPending:true,deletedLists:[],deletedEntries:[]};
      }else{state.readingSync.enabled=true;state.readingSync.language=language;state.readingSync.setupPending=true;state.readingSync.teardownPending=false;}
      state.readingSync.signedOut=false;state.readingSync.attemptInProgress=false;requestReadingSync(state.readingSync);
    });
  }
  async loginReadingSync(owner:string,language:string):Promise<void> {
    if(!owner.trim() || /^~\d{4}-.+/.test(owner))throw new Error('Sign in with a permanent Wikipedia account');validLanguage(language);
    return this.mutate((state)=>{
      state.readingSyncGeneration=(state.readingSyncGeneration || 0)+1;
      if(state.readingSync?.owner!==owner){
        state.lists.forEach((list)=>{list.remoteId=0;list.dirty=true;});state.saved.forEach((page)=>page.remoteId=0);
        // Login checks server setup; it does not create a remote account list.
        state.readingSync={enabled:true,owner,language,cursor:'',setupPending:false,deletedLists:[],deletedEntries:[]};
      }else{state.readingSync.enabled=true;state.readingSync.language=language;state.readingSync.cursor='';}
      // LoginActivity clears both deletion-ID preferences before manual force sync.
      state.readingSync.deletedLists=[];state.readingSync.deletedEntries=[];
      state.readingSync.signedOut=false;state.readingSync.attemptInProgress=false;requestReadingSync(state.readingSync);
    });
  }
  async claimReadingSyncRequest(owner:string,generation?:number):Promise<number> {
    let claimed=0;
    await this.syncMutation(owner,(state)=>{if(state.readingSync){claimReadingSync(state.readingSync);claimed=state.readingSync.attemptSequence || 0;}},generation);
    return claimed;
  }
  async completeReadingSyncRequest(owner:string,claimed:number,generation:number):Promise<void> {
    return this.mutate((state)=>{if(state.readingSync)state.readingSync.attemptInProgress=false;},()=>{
      const config=this.state.readingSync;
      return !!config && config.owner===owner && (this.state.readingSyncGeneration || 0)===generation && config.attemptSequence===claimed;
    });
  }
  async recoverInterruptedReadingSync():Promise<void> {
    // Only the next exclusive download-lease owner may call this after open.
    // WorkManager 2.11.2 re-enqueues unfinished RUNNING work. A completed 401
    // clears attemptInProgress and is therefore never recovered here.
    return this.mutate((state)=>{
      const config=state.readingSync;if(!config)return;
      config.attemptInProgress=false;
      if((config.requestSequence || 0)<=(config.attemptSequence || 0))requestReadingSync(config);
    },()=>readingSyncHasWork(this.state.readingSync) && this.state.readingSync?.attemptInProgress===true);
  }
  async requestReadingTeardown():Promise<void> {
    return this.mutate((state)=>{
      const config=state.readingSync;if(!config)throw new Error('No reading-list sync account');
      state.readingSyncGeneration=(state.readingSyncGeneration || 0)+1;
      config.enabled=false;config.setupPending=false;config.teardownPending=true;config.attemptInProgress=false;requestReadingSync(config);
    });
  }
  async prepareReadingTeardown(owner:string,generation:number):Promise<void> {
    return this.syncMutation(owner,(state)=>{
      if(!state.readingSync?.teardownPending)return;
      state.lists.forEach((list)=>list.remoteId=0);state.saved.forEach((page)=>page.remoteId=0);
    },generation);
  }
  async disableReadingSync(): Promise<void> { return this.mutate((state)=>{state.readingSyncGeneration=(state.readingSyncGeneration || 0)+1;if(state.readingSync){state.readingSync.enabled=false;state.readingSync.attemptInProgress=false;}}); }
  async logoutReadingSync():Promise<void> {
    return this.mutate((state)=>{
      state.readingSyncGeneration=(state.readingSyncGeneration || 0)+1;
      if(state.readingSync){state.readingSync.enabled=false;state.readingSync.cursor='';state.readingSync.signedOut=true;state.readingSync.attemptInProgress=false;}
    });
  }
  async resetReadingSync(): Promise<void> { return this.mutate((state)=>{state.readingSyncGeneration=(state.readingSyncGeneration || 0)+1;state.readingSync=undefined;state.lists.forEach((list)=>{list.remoteId=0;list.dirty=true;});state.saved.forEach((page)=>page.remoteId=0);}); }
  async syncMutation(owner:string, change:(state:LibraryState)=>void, generation?:number): Promise<void> {
    return this.mutate((state)=>{if(!readingSyncHasWork(state.readingSync) || state.readingSync?.owner!==owner || generation!==undefined && (state.readingSyncGeneration || 0)!==generation)throw new Error('Reading-list sync account or session changed');change(state);});
  }
  async feedPreferences(items: FeedPreference[]): Promise<void> { validateFeedPreferences(items); const next = items.map((item) => ({ kind:item.kind, enabled:item.enabled })); return this.mutate((state) => { state.feedPreferences = next; }); }
  async watchFilters(filters: WatchFilters): Promise<void> { watchParameters(filters); const next = JSON.parse(JSON.stringify(filters)) as WatchFilters; return this.mutate((state) => { state.watchFilters = next; }); }
  async contributionNamespaces(excluded:number[]):Promise<void> {contributionNamespaces(excluded);const next=excluded.slice();return this.mutate((state)=>{state.contributionExcludedNamespaces=next;});}
  talkTemplates(): TalkTemplate[] { return (this.snapshot().talkTemplates || []).sort((a, b) => a.order - b.order); }
  async saveTalkTemplate(id: number, subject: string, message: string): Promise<void> {
    const name = subject.trim(); if (!name || !message.trim()) throw new Error('Enter a subject and message');
    return this.mutate((state) => {
      const items = state.talkTemplates || [];
      if (items.some((item) => item.id !== id && item.subject === name)) throw new Error('A saved message with this subject already exists');
      if (id) { const item = items.find((entry) => entry.id === id); if (!item) throw new Error('Saved message not found'); item.subject = name; item.message = message; }
      else {
        const next = state.nextTalkTemplateId || Math.max(0, ...items.map((item) => item.id)) + 1;
        items.push({ id:next, type:0, order:Math.max(0, ...items.map((item) => item.order)) + 1, title:'', subject:name, message }); state.nextTalkTemplateId = next + 1;
      }
      state.talkTemplates = items;
    });
  }
  async removeTalkTemplates(ids: number[]): Promise<void> {
    return this.mutate((state) => { state.talkTemplates = (state.talkTemplates || []).filter((item) => !ids.includes(item.id)); state.talkTemplates.sort((a, b) => a.order - b.order).forEach((item, index) => item.order = index + 1); });
  }
  async restoreTalkTemplates(deleted: TalkTemplate[]): Promise<void> {
    const restore = JSON.parse(JSON.stringify(deleted)) as TalkTemplate[];
    return this.mutate((state) => {
      const items = state.talkTemplates || [];
      if (restore.some((item) => items.some((current) => current.id === item.id || current.subject === item.subject))) throw new Error('A saved message conflicts with the deleted messages');
      restore.sort((a, b) => a.order - b.order).forEach((item) => items.splice(Math.min(items.length, Math.max(0, item.order - 1)), 0, item));
      items.forEach((item, index) => item.order = index + 1); state.talkTemplates = items;
      state.nextTalkTemplateId = Math.max(state.nextTalkTemplateId || 1, ...items.map((item) => item.id + 1));
    });
  }
  async moveTalkTemplate(id: number, delta: number): Promise<void> {
    if (delta !== -1 && delta !== 1) throw new Error('Invalid saved message movement');
    return this.mutate((state) => {
      const items = (state.talkTemplates || []).sort((a, b) => a.order - b.order), index = items.findIndex((item) => item.id === id);
      if (index < 0) throw new Error('Saved message not found');
      const target = index + delta; if (target >= 0 && target < items.length) { const item = items.splice(index, 1)[0]; items.splice(target, 0, item); }
      items.forEach((item, position) => item.order = position + 1); state.talkTemplates = items;
    });
  }
  async saveTalkDraft(page: PageRef, commentId: string, subject: string, text: string): Promise<void> {
    const key = pageKey(page);
    return this.mutate((state) => {
      state.talkDrafts = (state.talkDrafts || []).filter((draft) => pageKey(draft.page) !== key || draft.commentId !== commentId);
      state.talkDrafts.push({ page, commentId, subject, text, modified: this.now() });
    });
  }
  async removeTalkDraft(page: PageRef, commentId: string): Promise<void> {
    const key = pageKey(page);
    return this.mutate((state) => { state.talkDrafts = (state.talkDrafts || []).filter((draft) => pageKey(draft.page) !== key || draft.commentId !== commentId); });
  }
  async talkSort(mode: number): Promise<void> {
    if (!Number.isInteger(mode) || mode < 0 || mode > 5) throw new Error('Invalid discussion sorting mode');
    return this.mutate((state) => { state.talkSort = mode; });
  }
  async markTalk(page: PageRef, version: string, read: boolean): Promise<void> {
    const key = pageKey(page) + ':' + version;
    return this.mutate((state) => { state.talkSeen = (state.talkSeen || []).filter((item) => item !== key); if (read) state.talkSeen.push(key); });
  }
  private readingListsState(state:LibraryState):string {
    return JSON.stringify({lists:state.lists,saved:state.saved,deletedLists:state.readingSync?.deletedLists || [],deletedEntries:state.readingSync?.deletedEntries || []});
  }
  private mutateReadingLists(change:(state:LibraryState)=>void,current:()=>boolean=()=>true):Promise<void> {
    return this.mutate(change,current,true);
  }
  private mutate(change: (state: LibraryState) => void, current: () => boolean = () => true, readingLists:boolean=false): Promise<void> {
    const operation = this.writes.then(async () => {
      if (!current()) return;
      const previous=readingLists?this.readingListsState(this.state):'';
      const next = clone(this.state); change(next);
      const remoteChanged=readingLists && previous!==this.readingListsState(next);
      if(remoteChanged && readingSyncHasWork(next.readingSync))requestReadingSync(next.readingSync!);
      await this.storage.write(JSON.stringify(next)); this.state = next;
      if(remoteChanged)this.readingListsChanged();
      this.changed();
    });
    this.writes = operation.catch(() => {}); return operation;
  }
  async createList(title: string, description: string = ''): Promise<void> {
    const name = title.trim(); if (!name) throw new Error('Enter a list name');
    return this.mutateReadingLists((state) => {
      if (state.lists.some((l) => l.title === name)) throw new Error('A list with this name already exists');
      state.lists.push({ id: state.nextListId++, title: name, description: description.trim(), modified: this.now(), dirty:true });
    });
  }
  async renameList(id: number, title: string, description: string): Promise<void> {
    if (id === 0) throw new Error('The default list cannot be renamed');
    const name = title.trim(); if (!name) throw new Error('Enter a list name');
    return this.mutateReadingLists((state) => {
      const list = state.lists.find((l) => l.id === id); if (!list) throw new Error('List not found');
      if (state.lists.some((l) => l.id !== id && l.title === name)) throw new Error('A list with this name already exists');
      list.title = name; list.description = description.trim(); list.modified = this.now(); list.dirty = true;
    });
  }
  async deleteList(id: number): Promise<void> {
    if (id === 0) throw new Error('The default list cannot be deleted');
    return this.mutateReadingLists((s) => {
      const list=s.lists.find((item)=>item.id===id);
      if(list?.remoteId && s.readingSync && !s.readingSync.deletedLists.includes(list.remoteId))s.readingSync.deletedLists.push(list.remoteId);
      s.lists = s.lists.filter((l) => l.id !== id); s.saved = s.saved.filter((p) => p.listId !== id);
    });
  }
  async save(page: Article, listId: number = 0, current: () => boolean = () => true): Promise<void> {
    const key = pageKey(page);
    return this.mutateReadingLists((s) => {
      if (!s.lists.some((l) => l.id === listId)) throw new Error('List not found');
      if (!s.saved.some((p) => p.listId === listId && pageKey(p.page) === key)) {
        const previous=s.saved.filter((entry)=>pageKey(entry.page)===key && entry.downloadRequested!==undefined);
        const requested=previous.length?previous.some((entry)=>entry.downloadRequested):s.settings.downloadSaved;
        s.saved.push({ listId, page, added: this.now(), modified: this.now(), offline: false,downloadRequested:requested });
      }
    }, current);
  }
  async importReadingLists(text:string):Promise<void> {
    const imported=parseReadingLists(text);
    return this.mutateReadingLists((state)=>{
      // Build the membership index once. Scanning every saved page for every
      // imported row made ordinary large exports quadratic on the UI thread.
      const membership=new Set<string>();
      state.saved.forEach((saved)=>membership.add(saved.listId+'\u0000'+pageKey(saved.page)));
      const listsByName=new Map<string,ReadingList>();
      state.lists.forEach((list)=>listsByName.set(list.title,list));
      imported.readingListsV1.forEach((entry)=>{
        let list=listsByName.get(entry.name);
        if(!list){list={id:state.nextListId++,title:entry.name,description:entry.description,modified:this.now(),dirty:true};state.lists.push(list);listsByName.set(entry.name,list);}
        const id=list.id;
        entry.pages.forEach((item)=>{
          const page:Article={title:item.title.replace(/_/g,' '),language:item.lang,namespace:item.ns,pageId:0,description:'',thumbnail:'',revision:0};
          const key=id+'\u0000'+pageKey(page);
          if(!membership.has(key)){state.saved.push({listId:id,page,added:this.now(),modified:this.now(),offline:false,downloadRequested:state.settings.downloadSaved});membership.add(key);}
        });
      });
    });
  }
  async bulkPages(source:number, keys:string[], destination:number, move:boolean):Promise<void> {
    if(source===destination)throw new Error('Choose a different reading list');
    return this.mutateReadingLists((state)=>{
      const from=state.lists.find((list)=>list.id===source);
      if(!from || (destination>=0 && !state.lists.some((list)=>list.id===destination)))throw new Error('List not found');
      const selected=state.saved.filter((saved)=>saved.listId===source && keys.includes(pageKey(saved.page)));
      if(!keys.length || new Set(selected.map((saved)=>pageKey(saved.page))).size!==new Set(keys).size)throw new Error('Selected articles have changed');
      selected.forEach((saved)=>{
        if(destination>=0 && !state.saved.some((item)=>item.listId===destination && pageKey(item.page)===pageKey(saved.page)))state.saved.push({listId:destination,page:saved.page,added:this.now(),modified:this.now(),offline:saved.offline,downloadRequested:saved.downloadRequested});
        if(move && saved.remoteId && from.remoteId && state.readingSync)state.readingSync.deletedEntries.push({listId:from.remoteId,entryId:saved.remoteId});
      });
      if(move)state.saved=state.saved.filter((saved)=>saved.listId!==source || !keys.includes(pageKey(saved.page)));
    });
  }
  async addSavedArticlesToList(keys:string[], destination:number, limit:number=5000):Promise<number> {
    let added=0;
    await this.mutateReadingLists((state)=>{
      if(!state.lists.some((list)=>list.id===destination))throw new Error('List not found');
      const selected=new Map<string,SavedPage>();
      state.saved.forEach((entry)=>{const key=pageKey(entry.page);if(keys.includes(key) && !selected.has(key))selected.set(key,entry);});
      // AddToReadingListDialog checks all requested titles before deduplication.
      if(state.saved.filter((entry)=>entry.listId===destination).length+selected.size>limit)throw new Error('This collection has reached its article limit');
      selected.forEach((saved,key)=>{
        if(state.saved.some((entry)=>entry.listId===destination && pageKey(entry.page)===key))return;
        const previous=state.saved.filter((entry)=>pageKey(entry.page)===key && entry.downloadRequested!==undefined);
        state.saved.push({listId:destination,page:saved.page,added:this.now(),modified:this.now(),offline:false,
          downloadRequested:previous.length?previous.some((entry)=>entry.downloadRequested):state.settings.downloadSaved});added++;
      });
    });
    return added;
  }
  async setOffline(page: PageRef, offline: boolean): Promise<void> {
    return this.mutate((s) => { s.saved.forEach((p) => { if (pageKey(p.page) === pageKey(page)) p.offline = offline; }); });
  }
  async setDownloadRequested(page:PageRef,requested:boolean):Promise<void> {
    return this.mutate((state)=>{state.saved.forEach((entry)=>{if(pageKey(entry.page)===pageKey(page))entry.downloadRequested=requested;});});
  }
  async unsave(page: PageRef, listId: number): Promise<void> {
    return this.mutateReadingLists((s) => {
      const found=s.saved.find((p)=>p.listId===listId && pageKey(p.page)===pageKey(page)), list=s.lists.find((item)=>item.id===listId);
      if(found?.remoteId && list?.remoteId && s.readingSync)s.readingSync.deletedEntries.push({listId:list.remoteId,entryId:found.remoteId});
      s.saved = s.saved.filter((p) => !(p.listId === listId && pageKey(p.page) === pageKey(page)));
    });
  }
  async deleteSavedArticles(keys: string[], listId?:number): Promise<SavedPage[]> {
    let removed: SavedPage[] = [];
    await this.mutateReadingLists((state) => {
      const selected=(entry:SavedPage):boolean=>keys.includes(pageKey(entry.page)) && (listId===undefined || entry.listId===listId);
      removed = state.saved.filter(selected);
      for (const entry of removed) {
        const list = state.lists.find((value) => value.id === entry.listId);
        if (entry.remoteId && list?.remoteId && state.readingSync) {
          state.readingSync.deletedEntries.push({listId:list.remoteId, entryId:entry.remoteId});
        }
      }
      state.saved = state.saved.filter((entry) => !selected(entry));
    });
    return removed;
  }
  async restoreSavedArticles(entries: SavedPage[]): Promise<void> {
    await this.mutateReadingLists((state) => {
      for (const entry of entries) {
        if (!state.lists.some((list) => list.id === entry.listId)) continue;
        if (state.saved.some((value) => value.listId === entry.listId && pageKey(value.page) === pageKey(entry.page))) continue;
        // The remote delete may already be in flight. Re-add rather than retain
        // an acknowledged identity that the server can no longer possess.
        // The pinned bulk undo constructs a new ReadingListPage(PageTitle),
        // which gets fresh timestamps and the current automatic-download default.
        const stamp=this.now();
        state.saved.push({listId:entry.listId,page:{...entry.page,revision:0},added:stamp,modified:stamp,offline:false,downloadRequested:state.settings.downloadSaved});
      }
    });
  }
  async recordVisit(page: Article, source:number = 2, visited:number = this.now()): Promise<void> {
    if(!Number.isFinite(visited) || !Number.isInteger(source) || source<0)throw new Error('Invalid history visit');
    return this.mutate((s) => {
      const previous = s.history.find((h) => pageKey(h.page) === pageKey(page));
      const seconds=s.pageReadingSeconds || {};
      const key=pageKey(page);seconds[key]=seconds[key] === undefined ? (previous?.timeSpentSec || 0) : seconds[key];s.pageReadingSeconds=seconds;
      // Match HistoryEntryDao.upsert: only a refresh of the same timestamp is
      // replaced. Earlier visits remain available to annual/history queries.
      const same=s.history.find((h)=>pageKey(h.page)===key && h.visited===visited);
      s.history = s.history.filter((h) => !(pageKey(h.page) === key && h.visited === visited));
      s.history.unshift({
        page,
        visited,
        source:same?.source === undefined ? source : same.source,
        scrollY: same?.scrollY || previous?.scrollY || 0,
        timeSpentSec: seconds[key]
      });
      s.history.sort((a,b)=>b.visited-a.visited);
    });
  }
  async readingPosition(page: PageRef, scrollY: number): Promise<void> {
    if (!Number.isFinite(scrollY) || scrollY < 0) throw new Error('Invalid reading position');
    return this.mutate((s) => { const previous = s.history.find((h) => pageKey(h.page) === pageKey(page)); if (previous) previous.scrollY = scrollY; });
  }
  /** PageImage time survives individual history deletion; clearing all history resets it. */
  async addReadingTime(page: PageRef, seconds: number): Promise<void> {
    if (!Number.isFinite(seconds) || seconds <= 0) return;
    return this.mutate((s) => {
      const previous = s.history.find((h) => pageKey(h.page) === pageKey(page));
      const totals=s.pageReadingSeconds || {},key=pageKey(page);
      if(previous || totals[key]!==undefined){
        totals[key]=(totals[key]===undefined ? (previous?.timeSpentSec || 0) : totals[key])+Math.floor(seconds);
        s.pageReadingSeconds=totals;s.history.forEach((entry)=>{if(pageKey(entry.page)===key)entry.timeSpentSec=totals[key];});
      }
    });
  }
  async clearHistory(): Promise<void> { return this.mutate((s) => { s.history = [];s.pageReadingSeconds={}; }); }
  async removeHistory(keys:string[]): Promise<HistoryPage[]> {
    let removed:HistoryPage[]=[];
    await this.mutate((state)=>{
      removed=state.history.filter((entry)=>keys.includes(pageKey(entry.page)));
      state.history=state.history.filter((entry)=>!keys.includes(pageKey(entry.page)));
    });
    return JSON.parse(JSON.stringify(removed)) as HistoryPage[];
  }
  async restoreHistory(entries:HistoryPage[]): Promise<void> {
    const restored=JSON.parse(JSON.stringify(entries)) as HistoryPage[];
    await this.mutate((state)=>{
      for(const entry of restored){
        const totals=state.pageReadingSeconds || {},key=pageKey(entry.page);
        totals[key]=Math.max(totals[key] || 0,entry.timeSpentSec || 0);state.pageReadingSeconds=totals;entry.timeSpentSec=totals[key];
        const current=state.history.find((item)=>pageKey(item.page)===key && item.visited===entry.visited);
        if(!current)state.history.push(entry);
      }
      state.history.sort((a,b)=>b.visited-a.visited);
    });
  }
  async navigatePage(page: Article, newTab: boolean = false): Promise<void> {
    return this.mutate((s) => {
      let tab = s.tabs.find((t) => t.id === s.activeTab);
      if (!tab || newTab) { tab = { id: s.nextTabId++, stack: [], position: -1 }; s.tabs.push(tab); s.activeTab = tab.id; }
      if (tab.position >= 0 && pageKey(tab.stack[tab.position]) === pageKey(page)) { tab.stack[tab.position] = page; return; }
      tab.stack = tab.stack.slice(0, tab.position + 1); tab.stack.push(page); tab.position = tab.stack.length - 1;
    });
  }
  async backgroundTab(page:Article):Promise<void> {
    return this.mutate((s)=>{
      const tab:BrowserTab={id:s.nextTabId++,stack:[page],position:0};
      if(!s.tabs.length)s.activeTab=tab.id;
      s.tabs.unshift(tab);
      // Pinned Android TabUtil prepends background tabs and removes from the
      // same end at MAX_TABS, preserving the currently selected foreground tab.
      while(s.tabs.length>100)s.tabs.shift();
    });
  }
  async selectTab(id: number): Promise<void> {
    return this.mutate((s) => { if (!s.tabs.some((t) => t.id === id)) throw new Error('Tab not found'); s.activeTab = id; });
  }
  async closeTab(id: number): Promise<void> {
    return this.mutate((s) => { s.tabs = s.tabs.filter((t) => t.id !== id); if (s.activeTab === id) s.activeTab = s.tabs.length ? s.tabs[s.tabs.length - 1].id : 0; });
  }
  async moveTab(delta: number): Promise<void> {
    return this.mutate((s) => {
      const tab = s.tabs.find((t) => t.id === s.activeTab);
      if (!tab || tab.position + delta < 0 || tab.position + delta >= tab.stack.length) throw new Error('No page in that direction');
      tab.position += delta;
    });
  }
  currentPage(): Article | null {
    const tab = this.snapshot().tabs.find((t) => t.id === this.state.activeTab); return tab && tab.position >= 0 ? tab.stack[tab.position] : null;
  }
  async saveDraft(draft: Draft): Promise<void> {
    return this.mutate((s) => { s.drafts = s.drafts.filter((d) => pageKey(d.page) !== pageKey(draft.page) || (d.section || '') !== (draft.section || '')); s.drafts.push(draft); });
  }
  async removeDraft(page: PageRef, section: string = ''): Promise<void> { return this.mutate((s) => { s.drafts = s.drafts.filter((d) => pageKey(d.page) !== pageKey(page) || (d.section || '') !== section); }); }
  async settings(value: Settings): Promise<void> {
    if(!['system','light','dark','black','sepia'].includes(value.theme))throw new Error('Invalid reading theme');
    if(value.fontFamily!==undefined && !['serif','sans-serif'].includes(value.fontFamily))throw new Error('Invalid reading font');
    const language=validLanguage(value.language);
    const languages=(value.appLanguages || [language]).map((code)=>validLanguage(code));
    if(!languages.length)throw new Error('Keep at least one Wikipedia language');
    const unique=[language].concat(languages.filter((code,index)=>code!==language && languages.indexOf(code)===index));
    if (value.textScale < 50 || value.textScale > 200) throw new Error('Text size is out of range');
    if (value.offlineQuotaMb !== undefined && (!Number.isFinite(value.offlineQuotaMb) || value.offlineQuotaMb < 16 || value.offlineQuotaMb > 16384)) throw new Error('Offline quota must be between 16 and 16384 MiB');
    return this.mutate((s) => { s.settings = Object.assign({},value,{language,appLanguages:unique}); });
  }
  lists(sort: number = 0): ReadingList[] {
    const lists = this.snapshot().lists;
    lists.sort((a, b) => {
      if (a.id === 0) return -1; if (b.id === 0) return 1;
      // Upstream ReadingList.sort(lists) intentionally has the reverse recent
      // direction from ReadingList.sort(pages) at this pinned version.
      if (sort === 2 || sort === 3) return (a.modified - b.modified) * (sort === 2 ? -1 : 1);
      const x = titleSort(a.title), y = titleSort(b.title); return (x < y ? -1 : x > y ? 1 : 0) * (sort === 1 ? -1 : 1);
    }); return lists;
  }
  saved(listId: number): SavedPage[] { return this.snapshot().saved.filter((p) => p.listId === listId); }
  async readingSort(mode:number, pages:boolean):Promise<void> {
    if(!Number.isInteger(mode) || mode<0 || mode>3)throw new Error('Invalid reading-list sort order');
    return this.mutate((state)=>{if(pages)state.readingPageSort=mode;else state.readingListSort=mode;});
  }
  sortedSaved(listId:number,sort:number=0):SavedPage[] {
    return this.saved(listId).sort((a,b)=>{
      // Android uses the opposite recent-direction constants for pages and lists.
      if(sort===2 || sort===3)return (a.modified-b.modified)*(sort===2?1:-1);
      const x=titleSort(articleDisplayTitle(a.page)),y=titleSort(articleDisplayTitle(b.page));return (x<y?-1:x>y?1:0)*(sort===1?-1:1);
    });
  }
  searchReadingLists(query:string):ReadingSearch {
    const state=this.snapshot(),needle=titleSort(query.trim());
    if(!needle)return {lists:this.lists(state.readingListSort || 0),pages:[]};
    const result:ReadingSearch={lists:[],pages:[]},seen=new Set<string>();
    state.lists.forEach((list)=>{
      if(titleSort(list.title).includes(needle))result.lists.push(list);
      state.saved.filter((saved)=>saved.listId===list.id).forEach((saved)=>{
        const key=pageKey(saved.page);
        if(titleSort(articleDisplayTitle(saved.page)).includes(needle) && !seen.has(key)){seen.add(key);result.pages.push(saved.page);}
      });
    });
    return result;
  }
  history(): HistoryPage[] {
    const state=this.snapshot(),seen=new Set<string>();
    return state.history.slice().sort((a,b)=>b.visited-a.visited).filter((entry)=>{
      const key=pageKey(entry.page);if(seen.has(key))return false;seen.add(key);
      if(state.pageReadingSeconds?.[key]!==undefined)entry.timeSpentSec=state.pageReadingSeconds[key];
      return true;
    });
  }
  pageImages(): PageImageRecord[] {
    return new PageImageStore(this.snapshot().pageImages || []).getAllPageImages();
  }
  findPageImages(lang: string, namespace: string, apiTitle: string): PageImageRecord[] {
    return new PageImageStore(this.snapshot().pageImages || []).findItemsBy(lang, namespace, apiTitle);
  }
  async upsertPageImageTimeSpent(
    lang: string,
    namespace: string,
    apiTitle: string,
    thumbUrl: string | null,
    description: string | null,
    timeSpent: number
  ): Promise<void> {
    return this.mutate((state) => {
      const store = new PageImageStore(state.pageImages || []);
      store.upsertForTimeSpent(lang, namespace, apiTitle, thumbUrl, description, timeSpent);
      state.pageImages = store.exportRecords();
    });
  }
  async upsertPageImageMetadata(
    lang: string,
    namespace: string,
    apiTitle: string,
    imageName: string | null,
    description: string | null,
    geoLat: number | null,
    geoLon: number | null
  ): Promise<void> {
    return this.mutate((state) => {
      const store = new PageImageStore(state.pageImages || []);
      store.upsertForMetadata(lang, namespace, apiTitle, imageName, description, geoLat, geoLon);
      state.pageImages = store.exportRecords();
    });
  }
  async clearPageImages(): Promise<void> {
    return this.mutate((state) => {
      state.pageImages = [];
    });
  }
  donationReminderConfig(): DonationReminderConfig {
    const current = this.snapshot().donationReminderConfig;
    return current ? cloneDonationReminderConfig(current) : defaultDonationReminderConfig();
  }
  async setDonationReminderConfig(config: DonationReminderConfig): Promise<void> {
    const copy = cloneDonationReminderConfig(config);
    return this.mutate((state) => {
      state.donationReminderConfig = copy;
    });
  }
}
export interface ReadingSearch { lists:ReadingList[]; pages:Article[]; }
