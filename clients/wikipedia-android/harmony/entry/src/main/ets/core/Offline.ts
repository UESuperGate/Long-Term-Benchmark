import { ArticleDocument, PageRef, StateStorage, pageKey, languageHost } from './WikiModel';
import { articleResources, cssResources, trustedResource, canonicalResource } from './Reader';
import { articleMediaInfo, isMediaInfoUrl, parseMediaInfo } from './MediaMetadata';
import { readerResources, isRelatedUrl, relatedImages } from './ReaderResources';
import { isMathScript, mathScriptResources } from './MathResources';

export interface ResourceRecord { url: string; key: string; bytes: number; mime: string; }
export interface DownloadReply { bytes: ArrayBuffer; mime: string; text: string; }
export class DownloadError extends Error {
  constructor(message: string, public retryable: boolean, public retryAfter: number = 0, public deferred: boolean = false, public allRequests: boolean = false, public cancelled: boolean = false) { super(message); }
}
export interface ResourceTransport {
  download(url: string): Promise<DownloadReply>;
  prepare?(urls: string[]): Promise<void>;
  committed?(url: string): Promise<void>;
  retain?(urls: string[],forcedUrls?:string[]): Promise<void>;
  retry?(urls: string[]): Promise<void>;
  pause?(): Promise<void>;
  resume?(): void;
}
export interface ResourceStorage {
  put(url: string, bytes: ArrayBuffer, mime: string): Promise<ResourceRecord>;
  verify(record: ResourceRecord): Promise<boolean>;
  collect(keys: string[]): Promise<void>;
}
export interface OfflineResource { url: string; record: ResourceRecord | null; }
export interface OfflineVersion { document: ArticleDocument; resources: OfflineResource[]; updated: number; }
export interface OfflineJob {
  key: string; document: ArticleDocument; status: string; error: string;
  resources: OfflineResource[]; updated: number; committed?: OfflineVersion; attempts?: number; nextAttempt?: number;
  resourceSchema?: number; forcedSave?:boolean;
}
interface OfflineState { schema: number; jobs: OfflineJob[]; nextDownloadAt?:number; }

export function activeDownloadWork(jobs: OfflineJob[]): boolean {
  return jobs.some((job)=>['queued','downloading'].includes(job.status) || job.status==='failed' && (job.nextAttempt || 0)>0);
}

// Deferred retry remains durable work, but must not keep a continuous transfer
// and its single-writer lease alive while no request can make progress.
export function immediateDownloadWork(jobs: OfflineJob[], now: number, nextDownloadAt: number = 0): boolean {
  return nextDownloadAt <= now && jobs.some((job)=>['queued','downloading'].includes(job.status));
}

// A durable, single-writer resource queue. A page only becomes available after
// every resource and transitive CSS dependency has committed. Incomplete work
// survives process death; completed objects are content-addressed and shared.
export class Offline {
  private state: OfflineState = { schema: 1, jobs: [] };
  private writes: Promise<void> = Promise.resolve();
  private worker: Promise<void> | null = null;
  private paused: boolean = false;
  private automaticEnabled:boolean=true;
  private retryTimer: number | null = null;
  lastError: string = '';
  constructor(private storage: StateStorage, private resources: ResourceStorage, private transport: ResourceTransport,
    private changed: () => void = () => {}, private quota: number = 512 * 1024 * 1024, private now: () => number = () => Date.now()) {}
  setQuota(bytes: number): void { if (!Number.isFinite(bytes) || bytes < 16 * 1024 * 1024) throw new Error('Offline quota must be at least 16 MiB'); this.quota = bytes; }
  usedBytes(): number {
    let total = 0; const keys: string[] = [];
    this.state.jobs.forEach((job) => job.resources.concat(job.committed?.resources || []).forEach((item) => {
      if (item.record && !keys.includes(item.record.key)) { keys.push(item.record.key); total += item.record.bytes; }
    })); return total;
  }
  private async persist(): Promise<void> {
    const value = JSON.stringify(this.state);
    const pending = this.writes.then(() => this.storage.write(value));
    this.writes = pending.catch(() => {}); await pending; this.changed();
  }
  snapshot(): OfflineJob[] { return JSON.parse(JSON.stringify(this.state.jobs)) as OfflineJob[]; }
  immediateWork(): boolean { return immediateDownloadWork(this.state.jobs.filter((job)=>this.automaticEnabled || job.forcedSave===true),this.now(),this.state.nextDownloadAt || 0); }
  async setAutomaticEnabled(enabled:boolean):Promise<void> {
    this.automaticEnabled=enabled;let changed=false;
    if(!enabled)this.state.jobs.forEach((job)=>{if(!job.forcedSave && job.status==='downloading'){job.status='queued';changed=true;}});
    if(changed)await this.persist();await this.syncTransport();
  }
  status(page: PageRef): string { return this.state.jobs.find((job) => job.key === pageKey(page))?.status || ''; }
  available(page: PageRef): boolean { return this.state.jobs.some((job) => job.key === pageKey(page) && (job.status === 'ready' || job.committed !== undefined)); }
  async open(): Promise<void> {
    const value = await this.storage.read();
    if (value) {
      const parsed = JSON.parse(value) as OfflineState;
      if (parsed.schema !== 1 || !Array.isArray(parsed.jobs)) throw new Error('Offline index needs recovery');
      this.state = parsed;
      for (const job of this.state.jobs) {
        if (job.key !== pageKey(job.document.page) || !Array.isArray(job.resources)) throw new Error('Offline index is invalid');
        for (const item of job.resources) {
          if (!trustedResource(item.url)) throw new Error('Offline resource is invalid');
          if (item.record && !await this.resources.verify(item.record)) { item.record = null; job.status = 'queued'; }
        }
        if (job.status === 'downloading') job.status = 'queued';
        if (job.committed) {
          for (const item of job.committed.resources) {
            if (!item.record || !await this.resources.verify(item.record)) { job.committed = undefined; break; }
          }
        }
      }
    }
    const upgrades=this.state.jobs.filter((job)=>job.resourceSchema!==5 && ['ready','queued','failed','waiting'].includes(job.status));
    for(const job of upgrades)await this.enqueue(job.document,'https://'+languageHost(job.document.page.language)+'.wikipedia.org',job.forcedSave===true);
    await this.persist(); await this.collect();
  }
  async enqueue(document: ArticleDocument, origin: string, forcedSave:boolean=false): Promise<void> {
    const key = pageKey(document.page);
    const existing = this.state.jobs.find((job) => job.key === key);
    if (existing && existing.resourceSchema===5 && existing.document.page.revision === document.page.revision && ['ready', 'queued', 'downloading'].includes(existing.status)) {
      if(forcedSave && !existing.forcedSave){
        const previous=existing.forcedSave;existing.forcedSave=true;
        try{await this.persist();}catch(error){existing.forcedSave=previous;throw error;}
        await this.syncTransport();
      }return;
    }
    const oldStatus = existing?.status || ''; if (existing) existing.status = 'cancelled';
    try {
    const urls = articleResources(document.html, origin + '/wiki/' + encodeURIComponent(document.page.title));
    articleMediaInfo(document).forEach((url)=>{if(!urls.includes(url))urls.push(url);});
    readerResources(document).forEach((url)=>{if(!urls.includes(url))urls.push(url);});
    const thumbnail = document.summary?.thumbnail?.source;
    if (thumbnail && trustedResource(thumbnail) && !urls.includes(thumbnail)) urls.push(thumbnail);
    (document.media || []).filter((m) => m.showInGallery && m.type === 'image').forEach((m) => m.sources.forEach((source) => {
      const url = source.src.startsWith('//') ? 'https:' + source.src : source.src;
      if (trustedResource(url) && !urls.includes(url)) urls.push(url);
    }));
    const committed: OfflineVersion | undefined = existing?.committed || (existing && oldStatus === 'ready' ? { document: existing.document, resources: existing.resources, updated: existing.updated } : undefined);
    const job: OfflineJob = { key, document, status: 'queued', error: '', updated: Date.now(), resources: urls.map((url) => ({ url, record: null })), committed, resourceSchema:5,forcedSave:forcedSave || existing?.forcedSave===true };
    if(existing && existing.document.page.revision===document.page.revision){
      for(const item of job.resources){
        const previous=existing.resources.find((resource)=>canonicalResource(resource.url)===canonicalResource(item.url));
        if(previous?.record && !previous.record.mime.includes('css') && !isMediaInfoUrl(item.url) && !isRelatedUrl(item.url) && !isMathScript(item.url) && await this.resources.verify(previous.record))item.record=previous.record;
      }
    }
    const previous = this.state.jobs; this.state.jobs = previous.filter((j) => j.key !== key).concat([job]);
    try { await this.persist(); } catch (e) { this.state.jobs = previous; if (existing) existing.status = oldStatus; throw e; }
    } catch (error) {if(existing)existing.status=oldStatus;throw error;}
  }
  async cancel(key: string): Promise<void> {
    const job = this.state.jobs.find((j) => j.key === key); if (!job) return;
    if (!['queued', 'downloading', 'waiting'].includes(job.status) && !(job.nextAttempt || 0)) return;
    job.status = 'cancelled'; job.nextAttempt = 0; await this.persist();
    await this.syncTransport();
  }
  async retry(key: string): Promise<void> {
    const job = this.state.jobs.find((j) => j.key === key); if (!job || !['failed', 'cancelled', 'waiting'].includes(job.status)) return;
    if(job.resourceSchema!==5){await this.enqueue(job.document,'https://'+languageHost(job.document.page.language)+'.wikipedia.org',job.forcedSave===true);this.start();return;}
    if(this.transport.retry)await this.transport.retry(job.resources.filter((item)=>!item.record).map((item)=>item.url));
    job.status = 'queued'; job.error = ''; job.attempts = 0; job.nextAttempt = 0; await this.persist(); this.start();
  }
  async retain(keys: string[]): Promise<void> {
    this.state.jobs.forEach((job) => { if (!keys.includes(job.key)) job.status = 'removed'; });
    this.state.jobs = this.state.jobs.filter((job) => keys.includes(job.key));
    await this.persist();
    await this.syncTransport();
    if (!this.worker) await this.collect();
  }
  async remove(key: string): Promise<void> { await this.retain(this.state.jobs.filter((job) => job.key !== key).map((job) => job.key)); }
  record(url: string, page: PageRef | null = null, revision: number = 0): ResourceRecord | null {
    const jobs = page ? this.state.jobs.filter((job) => job.key === pageKey(page)) : this.state.jobs;
    for (const job of jobs) {
      const resources = page && job.committed?.document.page.revision === revision ? job.committed.resources : job.resources;
      const item = resources.find((r) => canonicalResource(r.url) === canonicalResource(url) && r.record !== null); if (item) return item.record;
      if (!page && job.committed) { const old = job.committed.resources.find((r) => canonicalResource(r.url) === canonicalResource(url) && r.record !== null); if (old) return old.record; }
    }
    return null;
  }
  async document(page: PageRef): Promise<ArticleDocument | null> {
    const job = this.state.jobs.find((j) => j.key === pageKey(page) && (j.status === 'ready' || j.committed !== undefined));
    if (!job) return null;
    const version: OfflineVersion = job.status === 'ready' ? job : job.committed as OfflineVersion;
    for (const item of version.resources) {
      if (!item.record || !await this.resources.verify(item.record)) {
        item.record = null;
        if (job.committed === version) job.committed = undefined;
        else job.status = 'failed';
        job.error = 'An offline resource is missing or damaged. Retry the download.'; await this.persist(); return null;
      }
    }
    return version.document;
  }
  private async collect(): Promise<void> {
    const keys: string[] = [];
    this.state.jobs.forEach((j) => j.resources.concat(j.committed?.resources || []).forEach((r) => { if (r.record) keys.push(r.record.key); }));
    await this.resources.collect(keys);
    await this.syncTransport();
  }
  private async syncTransport():Promise<void> {
    if(this.transport.retain)await this.transport.retain(this.pendingResourceUrls(),this.pendingResourceUrls(true));
  }
  private pendingResourceUrls(forcedOnly:boolean=false):string[] {
    const urls:string[]=[];
    this.state.jobs.filter((job)=>(this.automaticEnabled || job.forcedSave===true) && (!forcedOnly || job.forcedSave===true) && (['queued','downloading'].includes(job.status) || ['failed','waiting'].includes(job.status) && (job.nextAttempt || 0)>0)).forEach((job)=>job.resources.forEach((item)=>{
      if(!item.record && !urls.includes(item.url))urls.push(item.url);
    }));return urls;
  }
  private delay(ms: number): Promise<void> {
    return new Promise((resolve) => setTimeout(resolve, Math.max(0, ms)));
  }
  private pacedHost(url: string): boolean {
    return /upload\.wikimedia\.org|commons\.wikimedia\.org/.test(url);
  }
  start(): void {
    this.paused = false;
    if(this.transport.resume)this.transport.resume();
    if (this.retryTimer !== null) { clearTimeout(this.retryTimer); this.retryTimer = null; }
    if (this.worker) return;
    this.worker = this.run().catch((e: Error) => { this.lastError = e.message; this.changed(); }).finally(() => {
      this.worker = null;
      const pending = this.state.jobs.filter((job) => (this.automaticEnabled || job.forcedSave===true) && ['failed', 'waiting'].includes(job.status) && (job.nextAttempt || 0) > 0);
      const queued=this.state.jobs.some((job)=>(this.automaticEnabled || job.forcedSave===true) && job.status==='queued');
      if (!this.paused && (pending.length || queued)) {
        const next = Math.max(this.state.nextDownloadAt || 0,queued?this.now():Math.min(...pending.map((job) => job.nextAttempt || 0)));
        this.retryTimer = setTimeout(() => this.start(), Math.max(1, next - this.now()));
      }
    });
  }
  async idle(): Promise<void> { if (this.worker) await this.worker; }
  async pause(): Promise<void> {
    this.paused = true;
    if (this.retryTimer !== null) { clearTimeout(this.retryTimer); this.retryTimer = null; }
    if(this.transport.pause)await this.transport.pause();
    await this.idle();
    await this.writes;
  }
  private async run(): Promise<void> {
    if((this.state.nextDownloadAt || 0)>this.now())return;
    this.state.nextDownloadAt=0;
    this.state.jobs.forEach((job) => {
      if (['failed', 'waiting'].includes(job.status) && (job.nextAttempt || 0) > 0 && (job.nextAttempt || 0) <= this.now()) { job.status = 'queued'; job.nextAttempt = 0; }
    });
    let job: OfflineJob | undefined;
    while (!this.paused && (job = this.state.jobs.find((j) => j.status === 'queued' && (this.automaticEnabled || j.forcedSave===true))) !== undefined) {
      const active = job; active.status = 'downloading'; active.error = ''; await this.persist();
      try {
        await this.syncTransport();
        if(this.transport.prepare)await this.transport.prepare(active.resources.filter((item)=>!item.record).map((item)=>item.url));
        for (let index = 0; index < active.resources.length; index++) {
          if(!this.automaticEnabled && !active.forcedSave){active.status='queued';await this.persist();break;}
          if (active.status !== 'downloading' || this.paused) break;
          const item = active.resources[index];
          await this.syncTransport();
          if (item.record && await this.resources.verify(item.record)) continue;
          const shared = active.committed ? null : this.record(item.url);
          if (shared && await this.resources.verify(shared) && !shared.mime.includes('css') && !isMediaInfoUrl(item.url) && !isRelatedUrl(item.url) && !isMathScript(item.url)) { item.record = shared; await this.persist(); continue; }
          const reply = await this.transport.download(item.url);
          if (active.status !== 'downloading') break;
          let total = 0; const seen: string[] = [];
          this.state.jobs.forEach((j) => j.resources.concat(j.committed?.resources || []).forEach((r) => { if (r.record && !seen.includes(r.record.key)) { seen.push(r.record.key); total += r.record.bytes; } }));
          if (total + reply.bytes.byteLength > this.quota) throw new Error('Offline storage limit reached. Remove downloads and retry.');
          if (reply.mime.includes('css')) {
            cssResources(reply.text, item.url).forEach((url) => { if (!active.resources.some((r) => r.url === url)) active.resources.push({ url, record: null }); });
          }
          if(isMediaInfoUrl(item.url)) {
            const info=parseMediaInfo(reply.text),thumbnail=info.thumbnail;
            const displayImage=info.mime.startsWith('image/') || thumbnail!==info.url;
            if(displayImage && trustedResource(thumbnail) && !active.resources.some((resource)=>resource.url===thumbnail))active.resources.push({url:thumbnail,record:null});
          }
          if(isRelatedUrl(item.url))relatedImages(reply.text).forEach((url)=>{if(!active.resources.some((resource)=>resource.url===url))active.resources.push({url,record:null});});
          if(isMathScript(item.url))mathScriptResources(reply.text,item.url).forEach((url)=>{if(!active.resources.some((resource)=>resource.url===url))active.resources.push({url,record:null});});
          if (active.resources.length > 3000) throw new Error('Article resource limit exceeded');
          item.record = await this.resources.put(item.url, reply.bytes, reply.mime);
          // Count consecutive failures without progress. A large article may
          // legitimately encounter independent rate limits on different files.
          // Verified/skipped cached entries do not reset this budget.
          active.attempts = 0; active.nextAttempt = 0; await this.persist();
          if(this.transport.committed)await this.transport.committed(item.url);
          // New CSS/MathJax/metadata edges are already durable before their
          // native task IDs are allocated. Ready still requires every byte.
          if(!this.paused && active.status==='downloading'){
            await this.syncTransport();
            if(this.transport.prepare)await this.transport.prepare(active.resources.filter((resource)=>!resource.record).map((resource)=>resource.url));
          }
          // Pace Commons/upload fetches so a dense article graph does not immediately re-trip HTTP 429.
          if (this.pacedHost(item.url)) await this.delay(200);
        }
        if (active.status === 'downloading') {
          if (this.paused) { active.status = 'queued'; await this.persist(); continue; }
          const previous = active.committed; active.status = 'ready'; active.updated = Date.now(); active.committed = undefined;
          try { await this.persist(); } catch (e) { active.committed = previous; throw e; }
        }
      } catch (e) {
        if(this.paused && active.status==='downloading') {active.status='queued';await this.persist();continue;}
        if(e instanceof DownloadError && e.cancelled && active.status==='downloading') {
          active.status='cancelled';active.error=e.message;active.nextAttempt=0;await this.persist();continue;
        }
        if (active.status === 'downloading' || active.status === 'ready') {
          const deferred = e instanceof DownloadError && e.deferred;
          const rateLimited = e instanceof DownloadError && e.allRequests;
          const attemptLimit = rateLimited ? 12 : 5;
          const baseBackoff = rateLimited ? 60000 : 30000;
          active.status = deferred ? 'waiting' : 'failed'; active.error = (e as Error).message; active.attempts = (active.attempts || 0) + (deferred ? 0 : 1);
          // Job backoff and queue-wide 429 cooldown share one deadline so resume cannot race the cooler.
          const exponential = Math.min(15 * 60 * 1000, baseBackoff * Math.pow(2, Math.max(0, active.attempts - 1)));
          const wait = Math.max(e instanceof DownloadError ? e.retryAfter : 0, exponential);
          const cooldown = rateLimited ? Math.max(90000, wait) : wait;
          active.nextAttempt = e instanceof DownloadError && e.retryable && active.attempts < attemptLimit ?
            this.now() + cooldown : 0;
          if (rateLimited) this.state.nextDownloadAt = this.now() + cooldown;
          await this.persist();
          if((this.state.nextDownloadAt || 0)>this.now())break;
        }
      }
    }
    await this.collect();
  }
}
