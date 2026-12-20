// Ported from org.wordpress.android.fluxc.{store.*, persistence.*}
// + org.wordpress.android.{datasets.*, repositories.*, userflags.*}
// Source boundary: WordPress-Android 23.6 (08547658c58a).

import { Post } from './Content';
import { AccountModel, SiteModel, UserFlagKey, UserFlagsRecord, defaultAccountModel } from './FluxCModels';

export class SiteStore {
  private sites: Map<number, SiteModel> = new Map<number, SiteModel>();
  private nextId: number = 1;

  upsertSite(site: SiteModel): SiteModel {
    const assignedId = site.localId > 0 ? site.localId : this.nextId++;
    if (assignedId >= this.nextId) {
      this.nextId = assignedId + 1;
    }
    const copy: SiteModel = {
      localId: assignedId,
      siteId: site.siteId,
      name: site.name,
      url: site.url,
      xmlRpcUrl: site.xmlRpcUrl,
      username: site.username,
      isWPCom: site.isWPCom,
      isJetpackConnected: site.isJetpackConnected,
      hasCapabilityEditPosts: site.hasCapabilityEditPosts,
      hasCapabilityPublishPosts: site.hasCapabilityPublishPosts,
      hasCapabilityManageOptions: site.hasCapabilityManageOptions,
      softwareVersion: site.softwareVersion,
    };
    this.sites.set(assignedId, copy);
    return copy;
  }

  getByLocalId(localId: number): SiteModel | null {
    return this.sites.get(localId) || null;
  }

  getByUrl(url: string): SiteModel | null {
    const clean = url.trim().replace(/\/+$/, '');
    let found: SiteModel | null = null;
    this.sites.forEach((site: SiteModel) => {
      if (!found && site.url.replace(/\/+$/, '') === clean) {
        found = site;
      }
    });
    return found;
  }

  getAll(): SiteModel[] {
    const out: SiteModel[] = [];
    this.sites.forEach((site: SiteModel) => out.push(site));
    return out;
  }

  deleteSite(localId: number): boolean {
    return this.sites.delete(localId);
  }
}

export class AccountStore {
  private account: AccountModel | null = null;

  getAccount(): AccountModel | null {
    return this.account;
  }

  hasAccessToken(): boolean {
    return this.account !== null && this.account.accessTokenPresent;
  }

  updateAccount(account: AccountModel): AccountModel {
    this.account = {
      userId: account.userId,
      username: account.username,
      displayName: account.displayName,
      email: account.email,
      avatarUrl: account.avatarUrl,
      primarySiteId: account.primarySiteId,
      accessTokenPresent: account.accessTokenPresent,
    };
    return this.account;
  }

  signOut(): void {
    this.account = defaultAccountModel('');
  }
}

export class PostRepository {
  private posts: Map<string, Post> = new Map<string, Post>();

  private keyFor(siteLocalId: number, post: Post): string {
    const idPart = post.localDraftKey || post.id || post.title;
    return String(siteLocalId) + ':' + post.type + ':' + idPart;
  }

  upsertPosts(siteLocalId: number, items: Post[]): void {
    items.forEach((item: Post) => {
      this.posts.set(this.keyFor(siteLocalId, item), item);
    });
  }

  getByTypeAndStatuses(siteLocalId: number, type: string, statuses: string[] = []): Post[] {
    const prefix = String(siteLocalId) + ':' + type + ':';
    const out: Post[] = [];
    this.posts.forEach((post: Post, key: string) => {
      if (key.startsWith(prefix)) {
        if (!statuses.length || statuses.includes(post.status)) {
          out.push(post);
        }
      }
    });
    return out;
  }

  removePost(siteLocalId: number, type: string, idOrDraftKey: string): boolean {
    return this.posts.delete(String(siteLocalId) + ':' + type + ':' + idOrDraftKey);
  }
}

export class UserFlagsStore {
  private flags: Record<string, string> = {};
  private updatedAtMs: number = 0;

  setFlag(key: UserFlagKey, value: string, nowMs: number = Date.now()): void {
    this.flags[key] = value;
    this.updatedAtMs = nowMs;
  }

  getFlag(key: UserFlagKey, fallback: string = ''): string {
    return Object.prototype.hasOwnProperty.call(this.flags, key) ? this.flags[key] : fallback;
  }

  getBoolean(key: UserFlagKey, fallback: boolean = false): boolean {
    const raw = this.getFlag(key, '');
    if (raw === 'true') {
      return true;
    }
    if (raw === 'false') {
      return false;
    }
    return fallback;
  }

  exportRecord(): UserFlagsRecord {
    const copy: Record<string, string> = {};
    Object.keys(this.flags).forEach((k: string) => {
      copy[k] = this.flags[k];
    });
    return { flags: copy, updatedAtMs: this.updatedAtMs };
  }
}
