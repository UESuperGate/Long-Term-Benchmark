// Ported from org.wordpress.android.{reader, ui.reader, ui.engagement, ui.recommend, ui.avatars, ui.suggestion, ui.history, viewmodel.history}
// Source boundary: WordPress-Android 23.6 (08547658c58a).

export interface ReaderPostItem {
  blogId: number;
  postId: number;
  title: string;
  authorName: string;
  excerpt: string;
  tagSlug: string;
  isLiked: boolean;
  isFollowed: boolean;
  numLikes: number;
  numComments: number;
  publishedIso: string;
}

export interface ReaderHistoryEntry {
  url: string;
  title: string;
  visitedAtMs: number;
}

export interface EngagementUserItem {
  name: string;
  login: string;
  avatarUrl: string;
  preferredSizePx: number;
}

export function gravatarAvatarUrl(rawUrl: string, sizePx: number = 96): string {
  const clean = rawUrl.trim();
  if (!clean) {
    return '';
  }
  const safeSize = Math.max(24, Math.min(512, Math.round(sizePx)));
  return clean.includes('?') ? clean.replace(/([?&])s=\d+/, '$1s=' + String(safeSize)) : clean + '?s=' + String(safeSize);
}

export class ReaderFeedController {
  private posts: ReaderPostItem[] = [];
  private selectedTag: string = 'discover';
  private history: ReaderHistoryEntry[] = [];

  setTag(tag: string): void {
    this.selectedTag = tag.trim().toLowerCase() || 'discover';
  }

  currentTag(): string {
    return this.selectedTag;
  }

  loadPosts(items: ReaderPostItem[]): void {
    this.posts = items.slice();
  }

  filteredPosts(): ReaderPostItem[] {
    if (this.selectedTag === 'discover' || this.selectedTag === 'all') {
      return this.posts.slice();
    }
    return this.posts.filter((p: ReaderPostItem) => p.tagSlug.toLowerCase() === this.selectedTag);
  }

  toggleLike(blogId: number, postId: number): ReaderPostItem | null {
    for (let i = 0; i < this.posts.length; i++) {
      const p = this.posts[i];
      if (p.blogId === blogId && p.postId === postId) {
        p.isLiked = !p.isLiked;
        p.numLikes = Math.max(0, p.numLikes + (p.isLiked ? 1 : -1));
        return p;
      }
    }
    return null;
  }

  recordHistory(url: string, title: string, nowMs: number = Date.now()): void {
    this.history = [{ url: url.trim(), title: title.trim(), visitedAtMs: nowMs }]
      .concat(this.history.filter((h: ReaderHistoryEntry) => h.url !== url.trim()));
  }

  recentHistory(): ReaderHistoryEntry[] {
    return this.history.slice();
  }
}

export function filterUserSuggestions(candidates: EngagementUserItem[], query: string): EngagementUserItem[] {
  const q = query.trim().toLowerCase().replace(/^@/, '');
  if (!q) {
    return candidates.slice();
  }
  return candidates.filter((u: EngagementUserItem) =>
    u.login.toLowerCase().includes(q) || u.name.toLowerCase().includes(q)
  );
}
