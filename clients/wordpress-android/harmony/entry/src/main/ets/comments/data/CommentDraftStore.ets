import { appPreferencesStore } from '../../persistence/AppPreferencesStore';

export class CommentDraftStore {
  private key(localSiteId: number, remoteCommentId: number): string {
    return `unified_comment_details_${localSiteId}-${remoteCommentId}`;
  }

  async read(localSiteId: number, remoteCommentId: number): Promise<string> {
    return await appPreferencesStore.getString(this.key(localSiteId, remoteCommentId), '');
  }

  async write(localSiteId: number, remoteCommentId: number, text: string): Promise<void> {
    const trimmed = text.trim();
    if (trimmed.length === 0) {
      await appPreferencesStore.remove(this.key(localSiteId, remoteCommentId));
      return;
    }
    await appPreferencesStore.setString(this.key(localSiteId, remoteCommentId), text);
  }

  async remove(localSiteId: number, remoteCommentId: number): Promise<void> {
    await appPreferencesStore.remove(this.key(localSiteId, remoteCommentId));
  }
}

export const commentDraftStore: CommentDraftStore = new CommentDraftStore();