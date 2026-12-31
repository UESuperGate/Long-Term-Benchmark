import { SiteRecord } from '../../persistence/model/SiteRecord';
import { commentsRepository } from '../data/CommentsRepository';
import { WpNetworkReachability } from '../../connectivity/WpNetworkReachability';

@ObservedV2
export class UnifiedCommentsEditPage2ViewModel {
  @Trace loading: boolean = true;
  @Trace saving: boolean = false;
  @Trace loadFailed: boolean = false;
  @Trace showDiscard: boolean = false;
  @Trace name: string = '';
  @Trace url: string = '';
  @Trace email: string = '';
  @Trace comment: string = '';
  @Trace nameError: boolean = false;
  @Trace urlError: boolean = false;
  @Trace emailError: boolean = false;
  @Trace commentError: boolean = false;
  @Trace message: string = '';
  private originalName: string = '';
  private originalUrl: string = '';
  private originalEmail: string = '';
  private originalComment: string = '';
  private site?: SiteRecord;
  private commentId: number = 0;
  private loadShownAt: number = 0;

  bind(site: SiteRecord, commentId: number): void {
    this.site = site;
    this.commentId = commentId;
  }

  async load(): Promise<void> {
    if (this.site === undefined || this.commentId <= 0) {
      this.loadFailed = true;
      this.loading = false;
      return;
    }
    this.loading = true;
    this.loadShownAt = Date.now();
    const record = await commentsRepository.fetchCommentEditContext(this.site, this.commentId);
    if (record === null) {
      this.loadError();
      return;
    }
    const minDelay = Math.max(0, 300 - (Date.now() - this.loadShownAt));
    if (minDelay > 0) {
      await new Promise<void>((resolve) => setTimeout(resolve, minDelay));
    }
    this.loadSucceeded(record.authorName, record.authorUrl, record.authorEmail, record.content);
  }

  loadSucceeded(name: string, url: string, email: string, comment: string): void {
    this.originalName = this.name = name;
    this.originalUrl = this.url = url;
    this.originalEmail = this.email = email;
    this.originalComment = this.comment = comment;
    this.loading = false;
    this.loadFailed = false;
  }

  loadError(): void {
    this.loading = false;
    this.loadFailed = true;
  }

  changed(): boolean {
    return this.name !== this.originalName || this.url !== this.originalUrl ||
      this.email !== this.originalEmail || this.comment !== this.originalComment;
  }

  canSave(): boolean {
    return this.changed() && !this.nameError && !this.urlError && !this.emailError &&
      !this.commentError && !this.loading && !this.saving;
  }

  setField(field: string, value: string): void {
    if (field === 'name') {
      this.name = value;
      this.nameError = value.trim().length === 0;
    }
    if (field === 'url') {
      this.url = value;
      this.urlError = value.trim().length > 0 && !/^(https?:\/\/)[^\s.]+\.[^\s]+/i.test(value);
    }
    if (field === 'email') {
      this.email = value;
      this.emailError = value.trim().length > 0 && !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(value);
    }
    if (field === 'comment') {
      this.comment = value;
      this.commentError = value.trim().length === 0;
    }
  }

  async save(): Promise<boolean> {
    if (!this.canSave() || this.site === undefined || this.saving) {
      return false;
    }
    if (!(await WpNetworkReachability.hasInternet())) {
      this.message = 'There is no network available';
      return false;
    }
    this.saving = true;
    try {
      const fields = {} as Record<string, string>;
      fields.content = this.comment;
      fields.author_name = this.name;
      fields.author_email = this.email;
      fields.author_url = this.url;
      await commentsRepository.updateCommentFields(this.site, this.commentId, fields);
      return true;
    } catch (_e) {
      this.message = 'An error occurred while editing the comment';
      return false;
    } finally {
      this.saving = false;
    }
  }
}