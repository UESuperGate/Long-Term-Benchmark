import { EngagedLikedItem, EngagedPerson } from '../components/NotificationsDetailPage/EngagedPeopleContent';
import { notificationsDetailRepository } from '../model/NotificationsDetailRepository';

export interface NotificationDetailItem {
  id: string;
  title: string;
  kind: string;
  author: string;
  postTitle: string;
  date: string;
  status: string;
  content: string;
  avatar: string;
  commentSiteId?: number;
  commentId?: number;
  blocksHtml?: string;
  engagedHeader?: EngagedLikedItem;
  engagedPeople?: EngagedPerson[];
  engagedLoading?: boolean;
  engagedError?: string;
  engagedHasMore?: boolean;
  engagedLoadingMore?: boolean;
}

@ObservedV2
export class NotificationsDetailPageViewModel {
  @Trace loading: boolean = true;
  @Trace currentIndex: number = 0;
  @Trace items: NotificationDetailItem[] = [];
  @Trace reply: string = '';
  @Trace replyExpanded: boolean = false;
  @Trace errorMessage: string = '';
  @Trace shouldClose: boolean = false;
  noteId: string = '';
  listFilter: string = 'ALL';
  fromPush: boolean = false;
  private engagementPage: number = 1;
  private lastFingerprint: string = '';

  receive(items: NotificationDetailItem[], selected: string): void {
    this.items = items;
    const index = items.findIndex((item: NotificationDetailItem) => item.id === selected);
    this.currentIndex = index >= 0 ? index : 0;
    this.loading = false;
    if (this.currentIndex < items.length) {
      void this.onNoteShown(items[this.currentIndex]);
    }
  }

  async bootstrap(selected: string, filter: string, fromPush: boolean): Promise<void> {
    this.noteId = selected;
    this.listFilter = filter.length > 0 ? filter : 'ALL';
    this.fromPush = fromPush;
    this.loading = true;
    let items = await notificationsDetailRepository.loadItems(this.listFilter, selected);
    if (items.length === 0 || items.find((item) => item.id === selected) === undefined) {
      const found = await notificationsDetailRepository.refreshSingleNote(selected);
      if (!found) {
        this.errorMessage = 'Notification not found';
        this.shouldClose = true;
        this.loading = false;
        return;
      }
      items = await notificationsDetailRepository.loadItems(this.listFilter, selected);
    }
    this.receive(items, selected);
  }

  async select(index: number): Promise<void> {
    if (index >= 0 && index < this.items.length) {
      this.currentIndex = index;
      this.noteId = this.items[index].id;
      await this.onNoteShown(this.items[index]);
    }
  }

  private async onNoteShown(item: NotificationDetailItem): Promise<void> {
    const fp = `${item.id}:${item.content.length}:${item.date}`;
    if (fp === this.lastFingerprint) {
      return;
    }
    this.lastFingerprint = fp;
    await notificationsDetailRepository.markReadAndSeen(item.id);
    if (item.kind === 'engagement') {
      await this.refreshEngagement(item.id, true);
    }
  }

  async action(action: string): Promise<void> {
    if (action === 'expandReply') {
      this.replyExpanded = true;
      return;
    }
    if (action === 'refreshEngagement') {
      if (this.currentIndex < this.items.length) {
        await this.refreshEngagement(this.items[this.currentIndex].id, true);
      }
      return;
    }
    if (action === 'loadMoreEngagement') {
      if (this.currentIndex < this.items.length) {
        await this.refreshEngagement(this.items[this.currentIndex].id, false);
      }
      return;
    }
    const item = this.items[this.currentIndex];
  if (item === undefined || item.kind !== 'comment') {
      return;
    }
    const siteId = item.commentSiteId ?? 0;
    const commentId = item.commentId ?? 0;
    if (siteId === 0 || commentId === 0) {
      return;
    }
    if (action === 'sendReply') {
      const text = this.reply.trim();
      if (text.length === 0) {
        return;
      }
      const ok = await notificationsDetailRepository.replyToComment(siteId, commentId, text);
      if (ok) {
        this.reply = '';
      }
      return;
    }
    if (action === 'approve') {
      await notificationsDetailRepository.moderateComment(siteId, commentId, 'approved');
    } else if (action === 'unapprove') {
      await notificationsDetailRepository.moderateComment(siteId, commentId, 'unapproved');
    } else if (action === 'spam') {
      await notificationsDetailRepository.moderateComment(siteId, commentId, 'spam');
    } else if (action === 'like') {
      await notificationsDetailRepository.likeComment(siteId, commentId, true);
    }
  }

  private async refreshEngagement(noteId: string, reset: boolean): Promise<void> {
    const index = this.items.findIndex((item) => item.id === noteId);
    if (index < 0) {
      return;
    }
    const item = this.items[index];
    if (reset) {
      this.engagementPage = 1;
      item.engagedLoading = true;
      item.engagedError = '';
      item.engagedPeople = [];
    } else {
      item.engagedLoadingMore = true;
      this.engagementPage += 1;
    }
    this.items = [...this.items];
    try {
      const people = await notificationsDetailRepository.loadEngagement(noteId, this.engagementPage);
      const merged = reset ? people : [...(item.engagedPeople ?? []), ...people];
      item.engagedPeople = merged;
      item.engagedHasMore = people.length >= 20;
      item.engagedLoading = false;
      item.engagedLoadingMore = false;
      item.engagedError = '';
    } catch (_error) {
      item.engagedLoading = false;
      item.engagedLoadingMore = false;
      item.engagedError = 'Could not load likes';
    }
    this.items = [...this.items];
  }
}