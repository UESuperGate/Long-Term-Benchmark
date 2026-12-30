import { newFullId } from './FullContract';
import { FullController } from './FullController';
import { FullDocumentPort } from './FullMySitePort';

export interface FullScan { id: string; date: string; status: string; issues: number; detail: string; }
export interface FullConnection { id: string; service: string; account: string; status: string; }
export interface FullCampaign { id: string; postId: string; goal: string; budget: string; days: number; status: string; result: string; }
export interface FullJetpackBackup {
  id: string; date: string; status: string; progress: number; connections?: FullConnection[];
}
export interface FullQrRequest { id: string; device: string; location: string; status: string; }
export interface FullJetpackDocument {
  backups: FullJetpackBackup[];
  scans: FullScan[];
  connections: FullConnection[];
  campaigns: FullCampaign[];
  qrRequest: FullQrRequest | null;
}

export function jetpackDocument(raw: string | null): FullJetpackDocument {
  if (raw === null) return { backups: [], scans: [], connections: [], campaigns: [], qrRequest: null };
  const doc: FullJetpackDocument = JSON.parse(raw) as FullJetpackDocument;
  return {
    backups: Array.isArray(doc.backups) ? doc.backups : [],
    scans: Array.isArray(doc.scans) ? doc.scans : [],
    connections: Array.isArray(doc.connections) ? doc.connections : [],
    campaigns: Array.isArray(doc.campaigns) ? doc.campaigns : [],
    qrRequest: doc.qrRequest === undefined ? null : doc.qrRequest
  };
}

export class FullJetpackPort extends FullDocumentPort {
  constructor(controller: FullController) { super(controller, 'jetpack'); }
  document(): FullJetpackDocument { return jetpackDocument(this.state().load.data); }
  canConfirmQr(request: FullQrRequest): boolean {
    if (request.status !== 'Pending') return false;
    if (!this.isControlled()) return true;
    const marker: number = request.id.lastIndexOf('-');
    const created: number = Number(request.id.slice(marker + 1));
    return marker >= 0 && Number.isFinite(created) && Date.now() - created <= 120000;
  }
  async restore(backupId: string): Promise<boolean> {
    if (backupId.length === 0) return false;
    return this.remote('restore', JSON.stringify({ backupId: backupId }));
  }
  async scan(): Promise<boolean> { return this.remote('scan', '{}'); }
  async connect(service: string): Promise<boolean> {
    if (service.trim().length === 0) return false;
    return this.remote('connect', JSON.stringify({ service: service.trim() }));
  }
  async disconnect(connectionId: string): Promise<boolean> {
    if (connectionId.length === 0) return false;
    return this.remote('disconnect', JSON.stringify({ connectionId: connectionId }));
  }
  async blaze(postId: string, goal: string, budget: string, days: number): Promise<boolean> {
    if (postId.trim().length === 0 || goal.trim().length === 0 || Number(budget) <= 0 || days <= 0) return false;
    return this.remote('blaze', JSON.stringify({ postId: postId.trim(), goal: goal.trim(), budget: budget, days: days }));
  }
  async inspectQr(code: string): Promise<boolean> {
    if (code.trim().length === 0) return false;
    return this.remote('inspectQr', JSON.stringify({ code: code.trim() }));
  }
  async confirmQr(requestId: string): Promise<boolean> {
    if (requestId.length === 0) return false;
    return this.remote('confirmQr', JSON.stringify({ requestId: requestId }));
  }
}

export class FullReaderPort extends FullDocumentPort {
  private articleSerial: number = 0;
  constructor(controller: FullController) { super(controller, 'reader'); }
  document(): FullReaderDocument {
    const raw: string | null = this.state().load.data;
    if (raw === null) return { tags: [], muted: [], reports: [], reblogs: [], articles: [] };
    const doc: FullReaderDocument = JSON.parse(raw) as FullReaderDocument;
    return { tags: Array.isArray(doc.tags) ? doc.tags : [], muted: Array.isArray(doc.muted) ? doc.muted : [],
      reports: Array.isArray(doc.reports) ? doc.reports : [], reblogs: Array.isArray(doc.reblogs) ? doc.reblogs : [],
      articles: Array.isArray(doc.articles) ? doc.articles : [] };
  }
  async addArticle(title: string, author: string, source: string, body: string): Promise<boolean> {
    if (!this.isControlled() || title.trim().length === 0 || body.trim().length === 0) return false;
    const doc: FullReaderDocument = this.document();
    this.articleSerial += 1;
    const article: FullControlledArticle = { id: 'local-' + newFullId() + '-' + String(this.articleSerial), title: title.trim(),
      author: author.trim(), source: source.trim(), body: body.trim(), saved: false, liked: false, comments: [] };
    doc.articles.unshift(article);
    return this.replace(JSON.stringify(doc));
  }
  async saved(id: string, saved: boolean): Promise<boolean> {
    if (!this.isControlled()) return false;
    const doc: FullReaderDocument = this.document();
    for (let article of doc.articles) if (article.id === id) { article.saved = saved; return this.replace(JSON.stringify(doc)); }
    return false;
  }
  async liked(id: string, liked: boolean): Promise<boolean> {
    if (!this.isControlled()) return false;
    const doc: FullReaderDocument = this.document();
    for (let article of doc.articles) if (article.id === id) { article.liked = liked; return this.replace(JSON.stringify(doc)); }
    return false;
  }
  async comment(id: string, body: string): Promise<boolean> {
    if (!this.isControlled() || body.trim().length === 0) return false;
    const doc: FullReaderDocument = this.document();
    for (let article of doc.articles) if (article.id === id) { article.comments.push(body.trim()); return this.replace(JSON.stringify(doc)); }
    return false;
  }
  async followTag(tag: string, follow: boolean): Promise<boolean> {
    if (tag.trim().length === 0) return false;
    return this.remote(follow ? 'followTag' : 'unfollowTag', JSON.stringify({ tag: tag.trim() }));
  }
  async muteSource(source: string): Promise<boolean> {
    if (source.length === 0) return false;
    return this.remote('muteSource', JSON.stringify({ source: source }));
  }
  async reportPost(postId: string, reason: string): Promise<boolean> {
    if (postId.length === 0 || reason.trim().length === 0) return false;
    return this.remote('reportPost', JSON.stringify({ postId: postId, reason: reason.trim() }));
  }
  async reblog(postId: string, note: string): Promise<boolean> {
    if (postId.length === 0) return false;
    return this.remote('reblog', JSON.stringify({ postId: postId, note: note }));
  }
}

export interface FullControlledArticle {
  id: string;
  title: string;
  author: string;
  source: string;
  body: string;
  saved: boolean;
  liked: boolean;
  comments: string[];
}
export interface FullReaderDocument {
  tags: string[];
  muted: string[];
  reports: string[];
  reblogs: string[];
  articles: FullControlledArticle[];
}

export function createFullJetpackPort(controller: FullController): FullJetpackPort { return new FullJetpackPort(controller); }
export function createFullReaderPort(controller: FullController): FullReaderPort { return new FullReaderPort(controller); }
