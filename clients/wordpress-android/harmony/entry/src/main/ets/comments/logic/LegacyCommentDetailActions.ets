import { SiteRecord } from '../../persistence/model/SiteRecord';
import { CommentRecord } from '../../persistence/model/CommentRecord';
import { commentsRepository } from '../data/CommentsRepository';
import { WpNetworkReachability } from '../../connectivity/WpNetworkReachability';
import { WpApiRootResolver, WpApiClientKind } from '../../connectivity/WpApiRootResolver';
import { DetailComment } from '../viewmodel/CommentsDetailPageViewModel';

function copyCommentRecord(source: CommentRecord, status?: string, iLike?: boolean): CommentRecord {
  const next: CommentRecord = {
    id: source.id,
    remoteCommentId: source.remoteCommentId,
    remotePostId: source.remotePostId,
    localSiteId: source.localSiteId,
    remoteSiteId: source.remoteSiteId,
    authorUrl: source.authorUrl,
    authorName: source.authorName,
    authorEmail: source.authorEmail,
    authorProfileImageUrl: source.authorProfileImageUrl,
    authorId: source.authorId,
    postTitle: source.postTitle,
    status: status !== undefined ? status : source.status,
    datePublished: source.datePublished,
    publishedTimestamp: source.publishedTimestamp,
    content: source.content,
    url: source.url,
    hasParent: source.hasParent,
    parentId: source.parentId,
    iLike: iLike !== undefined ? iLike : source.iLike
  };
  return next;
}

export interface CommentActionCallbacks {
  onCommentUpdated: (comment: CommentRecord) => void;
  onReplyCleared: () => void;
  onError: (message: string) => void;
  onSubmitting: (active: boolean) => void;
}

function v11StatusForAction(action: string, comment: CommentRecord): string | undefined {
  switch (action) {
    case 'approve':
      return 'approved';
    case 'unapprove':
      return 'hold';
    case 'spam':
      return 'spam';
    case 'unspam':
      return 'approved';
    case 'trash':
      return 'trash';
    case 'delete':
      return 'deleted';
    default:
      return undefined;
  }
}

function v2StatusForAction(action: string): string | undefined {
  switch (action) {
    case 'approve':
      return 'approve';
    case 'unapprove':
      return 'hold';
    case 'spam':
      return 'spam';
    case 'unspam':
      return 'unspam';
    case 'trash':
      return 'trash';
    case 'restore':
      return 'untrash';
    default:
      return undefined;
  }
}

export class LegacyCommentDetailActions {
  private submitting: boolean = false;

  async handleAction(site: SiteRecord, comment: CommentRecord, action: string, replyText: string,
    callbacks: CommentActionCallbacks): Promise<void> {
    if (action === 'sendReply') {
      await this.sendReply(site, comment, replyText, callbacks);
      return;
    }
    if (action === 'like') {
      await this.toggleLike(site, comment, true, callbacks);
      return;
    }
    if (['approve', 'unapprove', 'spam', 'unspam', 'trash', 'delete'].includes(action)) {
      await this.moderate(site, comment, action, callbacks);
    }
  }

  private async sendReply(site: SiteRecord, parent: CommentRecord, replyText: string,
    callbacks: CommentActionCallbacks): Promise<void> {
    const trimmed = replyText.trim();
    if (trimmed.length === 0 || this.submitting) {
      return;
    }
    if (!(await WpNetworkReachability.hasInternet())) {
      callbacks.onError('no_network_message');
      return;
    }
    this.submitting = true;
    callbacks.onSubmitting(true);
    try {
      const kind = WpApiRootResolver.resolveClientKind(site);
      if (kind === WpApiClientKind.WPCOM_REST) {
        await commentsRepository.replyV11(site, parent, trimmed);
        if (parent.status !== 'approved') {
          await commentsRepository.updateStatusV11(site, parent, 'approved');
        }
      } else {
        await commentsRepository.replyV2(site, parent, trimmed);
      }
      callbacks.onReplyCleared();
      const refreshed = await commentsRepository.fetchCommentDetailV2(site, parent.remoteCommentId);
      if (refreshed !== null) {
        callbacks.onCommentUpdated(refreshed);
      }
    } catch (error) {
      callbacks.onError(String(error));
    } finally {
      this.submitting = false;
      callbacks.onSubmitting(false);
    }
  }

  private async moderate(site: SiteRecord, comment: CommentRecord, action: string,
    callbacks: CommentActionCallbacks): Promise<void> {
    if (this.submitting) {
      return;
    }
    if (!(await WpNetworkReachability.hasInternet())) {
      callbacks.onError('no_network_message');
      return;
    }
    this.submitting = true;
    callbacks.onSubmitting(true);
    const previous = comment.status;
    try {
      const kind = WpApiRootResolver.resolveClientKind(site);
      if (action === 'delete') {
        if (kind === WpApiClientKind.WPCOM_REST) {
          await commentsRepository.deletePermanentV11(site, comment.remoteCommentId);
        } else {
          await commentsRepository.deletePermanentV2(site, comment.remoteCommentId);
        }
        callbacks.onCommentUpdated(copyCommentRecord(comment, 'deleted'));
        return;
      }
      let updated: CommentRecord;
      if (kind === WpApiClientKind.WPCOM_REST) {
        const st = v11StatusForAction(action, comment);
        if (st === undefined) {
          return;
        }
        updated = await commentsRepository.updateStatusV11(site, comment, st);
      } else {
        const st = v2StatusForAction(action);
        if (st === undefined) {
          return;
        }
        updated = await commentsRepository.updateStatusV2(site, comment.remoteCommentId, st);
      }
      callbacks.onCommentUpdated(updated);
    } catch (error) {
      callbacks.onCommentUpdated(copyCommentRecord(comment, previous));
      callbacks.onError(String(error));
    } finally {
      this.submitting = false;
      callbacks.onSubmitting(false);
    }
  }

  private async toggleLike(site: SiteRecord, comment: CommentRecord, like: boolean,
    callbacks: CommentActionCallbacks): Promise<void> {
    if (!commentsRepository.canUseWpComLikes(site) || this.submitting) {
      return;
    }
    if (!(await WpNetworkReachability.hasInternet())) {
      callbacks.onError('no_network_message');
      return;
    }
    const previous = comment.iLike;
    callbacks.onCommentUpdated(copyCommentRecord(comment, undefined, like));
    this.submitting = true;
    try {
      const updated = await commentsRepository.toggleLikeV11(site, comment, like);
      callbacks.onCommentUpdated(updated);
    } catch (error) {
      callbacks.onCommentUpdated(copyCommentRecord(comment, undefined, previous));
      callbacks.onError(String(error));
    } finally {
      this.submitting = false;
    }
  }
}

export const legacyCommentDetailActions: LegacyCommentDetailActions = new LegacyCommentDetailActions();

export function recordToDetailComment(record: CommentRecord, site: SiteRecord): DetailComment {
  const canMod = commentsRepository.canModerate(site);
  const likes = commentsRepository.canUseWpComLikes(site);
  return {
    remoteCommentId: record.remoteCommentId,
    author: record.authorName.length > 0 ? record.authorName : 'Anonymous',
    postTitle: record.postTitle,
    date: record.datePublished,
    status: record.status,
    content: record.content,
    avatar: record.authorProfileImageUrl,
    canModerate: canMod,
    canSpam: canMod,
    canLike: likes,
    canEdit: canMod,
    canTrash: canMod,
    canReply: true
  };
}