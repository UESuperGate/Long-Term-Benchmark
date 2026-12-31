import { wordPressRdbStore } from '../../persistence/WordPressRdbStore';
import { isPublishable } from '../PostEditorUtils';

export interface EditPostPageParams {
  siteLocalId?: number;
  postLocalId?: number;
  title?: string;
  content?: string;
  excerpt?: string;
  isNewPost?: boolean;
}

@ObservedV2
export class EditPostPageViewModel {
  @Trace title: string = '';
  @Trace content: string = '';
  @Trace excerpt: string = '';
  @Trace dirty: boolean = false;
  @Trace editorReady: boolean = true;
  private siteLocalId: number = 0;
  private postLocalId: number = 0;
  private isNewPost: boolean = true;
  private openedTitle: string = '';
  private openedContent: string = '';
  private openedExcerpt: string = '';

  configure(params: EditPostPageParams): void {
    this.siteLocalId = params.siteLocalId ?? 0;
    this.postLocalId = params.postLocalId ?? 0;
    this.isNewPost = params.isNewPost !== false;
    this.title = params.title ?? '';
    this.content = params.content ?? '';
    this.excerpt = params.excerpt ?? '';
    this.openedTitle = this.title;
    this.openedContent = this.content;
    this.openedExcerpt = this.excerpt;
    this.dirty = false;
  }

  setTitle(value: string): void {
    this.title = value;
    this.dirty = true;
  }

  setContent(value: string): void {
    this.content = value;
    this.dirty = true;
  }

  setExcerpt(value: string): void {
    this.excerpt = value;
    this.dirty = true;
  }

  canPublish(): boolean {
    return isPublishable(this.title, this.content, this.excerpt);
  }

  hasChangesSinceOpen(): boolean {
    return this.title !== this.openedTitle || this.content !== this.openedContent ||
      this.excerpt !== this.openedExcerpt;
  }

  /** EditPostActivity.kt:1573 / EditPostRepository.kt:259 — simplified local persist on exit. */
  async trySaveOnExit(force: boolean = false): Promise<'saved' | 'deleted_draft' | 'cancelled'> {
    if (!this.editorReady) {
      return 'cancelled';
    }
    const publishable = this.canPublish();
    if (!publishable && this.isNewPost) {
      return 'deleted_draft';
    }
    if (!publishable) {
      return 'cancelled';
    }
    if (!force && !this.hasChangesSinceOpen() && !this.isNewPost) {
      return 'cancelled';
    }
    const nowIso = new Date().toISOString();
    const localId = this.postLocalId > 0 ? this.postLocalId : Date.now();
    await wordPressRdbStore.upsertLocalPost(
      localId, this.siteLocalId, this.title, 'draft', false, nowIso);
    this.postLocalId = localId;
    this.dirty = false;
    return 'saved';
  }
}