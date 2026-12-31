import { SiteRecord } from '../../persistence/model/SiteRecord';
import { CommentRecord } from '../../persistence/model/CommentRecord';
import { commentsRepository } from '../data/CommentsRepository';
import { commentBrowseSession } from '../data/CommentBrowseSession';
import { commentDraftStore } from '../data/CommentDraftStore';
import { WpNetworkReachability } from '../../connectivity/WpNetworkReachability';
import { WpApiRootResolver, WpApiClientKind } from '../../connectivity/WpApiRootResolver';
import { pasteboard } from '@kit.BasicServicesKit';

export interface UnifiedDetailComment {
  id: number;
  status: string;
  statusLabel: string;
  author: string;
  avatar: string;
  postTitle: string;
  date: string;
  parentAuthor: string;
  parentSnippet: string;
  content: string;
  commentUrl: string;
  canModerate: boolean;
  canLike: boolean;
  liked: boolean;
  replyCount: number;
  bio: string;
  website: string;
  email: string;
  ipAddress: string;
}

function statusLabel(status: string): string {
  if (status === 'unapproved' || status === 'hold') {
    return 'Pending';
  }
  if (status === 'spam') {
    return 'Spam';
  }
  if (status === 'trash') {
    return 'Trash';
  }
  return 'Approved';
}

function withLiked(item: UnifiedDetailComment, liked: boolean): UnifiedDetailComment {
  const next: UnifiedDetailComment = {
    id: item.id,
    status: item.status,
    statusLabel: item.statusLabel,
    author: item.author,
    avatar: item.avatar,
    postTitle: item.postTitle,
    date: item.date,
    parentAuthor: item.parentAuthor,
    parentSnippet: item.parentSnippet,
    content: item.content,
    commentUrl: item.commentUrl,
    canModerate: item.canModerate,
    canLike: item.canLike,
    liked: liked,
    replyCount: item.replyCount,
    bio: item.bio,
    website: item.website,
    email: item.email,
    ipAddress: item.ipAddress
  };
  return next;
}

function mapRecord(record: CommentRecord, site: SiteRecord, replyCount: number = 0): UnifiedDetailComment {
  const mapped: UnifiedDetailComment = {
    id: record.remoteCommentId,
    status: record.status,
    statusLabel: statusLabel(record.status),
    author: record.authorName.length > 0 ? record.authorName : 'Anonymous',
    avatar: record.authorProfileImageUrl,
    postTitle: record.postTitle,
    date: record.datePublished,
    parentAuthor: '',
    parentSnippet: '',
    content: record.content,
    commentUrl: record.url,
    canModerate: commentsRepository.canModerate(site),
    canLike: commentsRepository.canUseWpComLikes(site),
    liked: record.iLike,
    replyCount,
    bio: '',
    website: record.authorUrl,
    email: record.authorEmail,
    ipAddress: ''
  };
  return mapped;
}

@ObservedV2
export class UnifiedCommentsDetailsPageViewModel {
  @Trace comments: UnifiedDetailComment[] = [];
  @Trace currentIndex: number = 0;
  @Trace loading: boolean = true;
  @Trace reply: string = '';
  @Trace replyOpen: boolean = false;
  @Trace authorOpen: boolean = false;
  @Trace pending: boolean = false;
  @Trace draftPrompt: boolean = false;
  @Trace confirmTrash: boolean = false;
  @Trace confirmDelete: boolean = false;
  @Trace message: string = '';
  siteId: number = 0;
  commentId: number = 0;
  private site?: SiteRecord;

  attachSite(site: SiteRecord): void {
    this.site = site;
    this.siteId = site.localId;
  }

  receive(items: UnifiedDetailComment[]): void {
    this.comments = items;
    const index = items.findIndex((item: UnifiedDetailComment) => item.id === this.commentId);
    this.currentIndex = index < 0 ? 0 : index;
    this.loading = false;
  }

  async loadInitial(commentId: number): Promise<boolean> {
    if (this.site === undefined) {
      return false;
    }
    this.commentId = commentId;
    this.loading = true;
    if (!(await WpNetworkReachability.hasInternet())) {
      this.message = 'There is no network available';
      this.loading = false;
      return false;
    }
    const record = await commentsRepository.fetchCommentDetailV2(this.site, commentId);
    if (record === null) {
      this.message = "Couldn't load the comment";
      this.loading = false;
      return false;
    }
    const sessionIds = commentBrowseSession.getIds();
    const ids = sessionIds.length > 0 ? sessionIds : [commentId];
    const loaded: UnifiedDetailComment[] = [];
    for (let i = 0; i < ids.length; i++) {
      if (ids[i] === commentId) {
        loaded.push(mapRecord(record, this.site, 0));
        continue;
      }
      const cached = await commentsRepository.getCommentCached(this.site, ids[i]);
      if (cached !== null) {
        loaded.push(mapRecord(cached, this.site, 0));
      }
    }
    this.comments = loaded;
    this.currentIndex = loaded.findIndex((c) => c.id === commentId);
    if (this.currentIndex < 0) {
      this.currentIndex = 0;
    }
    this.reply = await commentDraftStore.read(this.site.localId, commentId);
    this.loading = false;
    return true;
  }

  select(index: number): void {
    if (index < 0 || index >= this.comments.length) {
      return;
    }
    this.currentIndex = index;
    this.commentId = this.comments[index].id;
    this.reply = '';
    if (this.site !== undefined) {
      void commentDraftStore.read(this.site.localId, this.commentId).then((draft: string) => {
        if (draft.length > 0) {
          this.reply = draft;
        }
      });
    }
    if (index >= this.comments.length - 2) {
      void this.appendFromSession();
    }
  }

  private async appendFromSession(): Promise<void> {
    if (this.site === undefined || !commentBrowseSession.canLoadMore()) {
      return;
    }
    commentBrowseSession.setLoading(true);
    const page = await commentsRepository.fetchRsListPage(this.site, commentBrowseSession.getFilter(), this.comments.length);
    commentBrowseSession.setLoading(false);
    if (page.comments.length === 0) {
      commentBrowseSession.markExhausted();
      return;
    }
    const ids = page.comments.map((c) => c.remoteCommentId);
    commentBrowseSession.append(ids);
    const merged = this.comments.slice();
    for (let i = 0; i < page.comments.length; i++) {
      merged.push(mapRecord(page.comments[i], this.site, 0));
    }
    this.comments = merged;
  }

  dismissReply(): void {
    if (this.reply.trim().length > 0) {
      this.draftPrompt = true;
    } else {
      this.replyOpen = false;
    }
  }

  async persistDraft(): Promise<void> {
    if (this.site === undefined) {
      return;
    }
    await commentDraftStore.write(this.site.localId, this.commentId, this.reply);
  }

  async perform(action: string): Promise<void> {
    if (this.site === undefined || this.pending) {
      return;
    }
    const current = this.comments[this.currentIndex];
    const record = await commentsRepository.getCommentCached(this.site, current.id);
    if (record === null) {
      return;
    }
    if (action === 'copyLink') {
      if (current.commentUrl.length === 0) {
        return;
      }
      const data = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, current.commentUrl);
      pasteboard.getSystemPasteboard().setData(data);
      return;
    }
    if (action === 'shareLink') {
      this.message = 'share';
      return;
    }
    if (action === 'reply') {
      await this.submitReply(record);
      return;
    }
    if (action === 'like') {
      await this.toggleLike(record, !current.liked);
      return;
    }
    if (['approve', 'unapprove', 'spam', 'trash', 'restore', 'delete'].includes(action)) {
      await this.moderate(record, action);
    }
  }

  private async submitReply(parent: CommentRecord): Promise<void> {
    const text = this.reply.trim();
    if (text.length === 0 || !(await WpNetworkReachability.hasInternet())) {
      return;
    }
    this.pending = true;
    try {
      const kind = WpApiRootResolver.resolveClientKind(this.site!);
      if (kind === WpApiClientKind.WPCOM_REST) {
        await commentsRepository.replyV11(this.site!, parent, text);
      } else {
        await commentsRepository.replyV2(this.site!, parent, text);
      }
      await commentDraftStore.remove(this.site!.localId, parent.remoteCommentId);
      this.reply = '';
      this.replyOpen = false;
      await this.reloadCurrent();
    } catch (error) {
      this.message = String(error);
    } finally {
      this.pending = false;
    }
  }

  private async reloadCurrent(): Promise<void> {
    if (this.site === undefined) {
      return;
    }
    const record = await commentsRepository.fetchCommentDetailV2(this.site, this.commentId);
    if (record === null) {
      return;
    }
    const copy = this.comments.slice();
    copy[this.currentIndex] = mapRecord(record, this.site, copy[this.currentIndex].replyCount);
    this.comments = copy;
  }

  private async toggleLike(record: CommentRecord, like: boolean): Promise<void> {
    if (!commentsRepository.canUseWpComLikes(this.site!)) {
      return;
    }
    const copy = this.comments.slice();
    copy[this.currentIndex] = withLiked(copy[this.currentIndex], like);
    this.comments = copy;
    try {
      const updated = await commentsRepository.toggleLikeV11(this.site!, record, like);
      copy[this.currentIndex] = withLiked(copy[this.currentIndex], updated.iLike);
      this.comments = copy;
    } catch (_e) {
      copy[this.currentIndex] = withLiked(copy[this.currentIndex], record.iLike);
      this.comments = copy;
    }
  }

  private async moderate(record: CommentRecord, action: string): Promise<void> {
    if (!(await WpNetworkReachability.hasInternet())) {
      this.message = 'no_network_message';
      return;
    }
    this.pending = true;
    try {
      const kind = WpApiRootResolver.resolveClientKind(this.site!);
      if (action === 'delete') {
        if (kind === WpApiClientKind.WPCOM_REST) {
          await commentsRepository.deletePermanentV11(this.site!, record.remoteCommentId);
        } else {
          await commentsRepository.deletePermanentV2(this.site!, record.remoteCommentId);
        }
        this.confirmDelete = false;
        return;
      }
      let status = 'approve';
      if (action === 'unapprove') {
        status = 'hold';
      }
      if (action === 'spam') {
        status = 'spam';
      }
      if (action === 'trash') {
        status = 'trash';
      }
      if (action === 'restore') {
        status = 'untrash';
      }
      if (kind === WpApiClientKind.WPCOM_REST) {
        const v11 = action === 'approve' ? 'approved' : status === 'hold' ? 'hold' : status;
        await commentsRepository.updateStatusV11(this.site!, record, v11);
      } else {
        await commentsRepository.updateStatusV2(this.site!, record.remoteCommentId, status);
      }
      this.confirmTrash = false;
      await this.reloadCurrent();
    } catch (error) {
      this.message = String(error);
    } finally {
      this.pending = false;
    }
  }
}