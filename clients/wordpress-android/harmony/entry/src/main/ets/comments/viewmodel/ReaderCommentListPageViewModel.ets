import { ReaderCommentItem, ReaderCommentListArguments } from '../model/ReaderCommentListPage/ReaderCommentItem';
import { ReaderCommentRepository } from '../../reader/data/ReaderCommentRepository';
import { ReaderCommentStore } from '../../persistence/ReaderCommentStore';
import { ReaderNetworkGate } from '../../reader/data/ReaderNetworkGate';
import { wpComRestClient } from '../../connectivity/WpComRestClient';

@ObservedV2
export class ReaderCommentListPageViewModel {
  @Trace state: string = 'loading';
  @Trace comments: ReaderCommentItem[] = [];
  @Trace loggedIn: boolean = false;
  @Trace commentsOpen: boolean = false;
  @Trace canLike: boolean = false;
  @Trace canModerate: boolean = false;
  @Trace online: boolean = true;
  @Trace replyId: number = 0;
  @Trace draft: string = '';
  @Trace following: boolean = false;
  @Trace menuId: number = 0;
  @Trace notice: boolean = false;
  blogId: number = 0;
  postId: number = 0;
  private page: number = 1;
  private pendingModerationId: number = 0;

  initialize(args: ReaderCommentListArguments): void {
    this.blogId = args.blog_id ?? 0;
    this.postId = args.post_id ?? 0;
    this.loggedIn = args.loggedIn ?? ReaderCommentRepository.hasAccessToken();
    this.commentsOpen = args.commentsOpen ?? true;
    this.canLike = args.canLike ?? this.loggedIn;
    this.canModerate = args.canModerate ?? false;
    this.online = args.online ?? true;
    this.refresh();
  }

  async refresh(): Promise<void> {
    await ReaderNetworkGate.refresh();
    this.online = ReaderNetworkGate.isAvailableSync();
    if (!this.online) {
      this.state = 'offline';
      this.comments = await ReaderCommentStore.listForPost(this.blogId, this.postId);
      return;
    }
    this.state = 'loading';
    try {
      const postResponse = await wpComRestClient.getV11(`sites/${this.blogId}/posts/${this.postId}/`);
      const postJson = JSON.parse(postResponse.body as string) as Record<string, Object>;
      const discussion = postJson['discussion'] as Record<string, Object> | undefined;
      this.commentsOpen = discussion === undefined || discussion['comments_open'] !== false;
      this.comments = await ReaderCommentRepository.fetchPage(this.blogId, this.postId, 1);
      this.page = 1;
      this.state = this.comments.length > 0 ? 'loaded' : 'empty';
    } catch (_e) {
      this.comments = await ReaderCommentStore.listForPost(this.blogId, this.postId);
      this.state = this.comments.length > 0 ? 'loaded' : 'error';
    }
  }

  async loadMore(): Promise<void> {
    this.page += 1;
    const more = await ReaderCommentRepository.fetchPage(this.blogId, this.postId, this.page);
    if (more.length === 0) {
      this.page -= 1;
    } else {
      this.comments = more;
    }
  }

  toggleReply(id: number): void {
    this.replyId = this.replyId === id ? 0 : id;
  }

  async toggleLike(item: ReaderCommentItem): Promise<void> {
    const liked = !item.liked;
    const prevLikes = item.likes;
    this.comments = this.comments.map((c: ReaderCommentItem): ReaderCommentItem => {
      if (c.id !== item.id) {
        return c;
      }
      return { id: c.id, parentId: c.parentId, level: c.level, author: c.author, authorBlogId: c.authorBlogId,
        avatar: c.avatar, date: c.date, text: c.text, isPostAuthor: c.isPostAuthor, liked: liked,
        likes: Math.max(0, c.likes + (liked ? 1 : -1)), pending: c.pending };
    });
    const ok = await ReaderCommentRepository.toggleLike(this.blogId, item.id, liked);
    if (!ok) {
      this.comments = this.comments.map((c: ReaderCommentItem): ReaderCommentItem => {
        if (c.id !== item.id) {
          return c;
        }
        return { id: c.id, parentId: c.parentId, level: c.level, author: c.author, authorBlogId: c.authorBlogId,
          avatar: c.avatar, date: c.date, text: c.text, isPostAuthor: c.isPostAuthor, liked: !liked,
          likes: prevLikes, pending: c.pending };
      });
    }
  }

  async submit(): Promise<void> {
    if (this.draft.trim().length === 0 || !this.online || !this.loggedIn) {
      return;
    }
    const text = this.draft.trim();
    const tempId = -Date.now();
    const temp: ReaderCommentItem = {
      id: tempId, parentId: this.replyId, level: this.replyId === 0 ? 0 : 1,
      author: '', authorBlogId: 0, avatar: $r('app.media.ic_user_placeholder_primary_24'),
      date: '', text: text, isPostAuthor: false, liked: false, likes: 0, pending: true
    };
    this.comments = [...this.comments, temp];
    this.draft = '';
    const savedReply = this.replyId;
    this.replyId = 0;
    const result = await ReaderCommentRepository.submit(this.blogId, this.postId, text, savedReply);
    if (result === undefined) {
      this.comments = this.comments.filter((c) => c.id !== tempId);
      this.draft = text;
      this.replyId = savedReply;
      this.state = 'error';
      return;
    }
    this.comments = this.comments.map((c) => c.id === tempId ? result : c);
    this.state = 'loaded';
  }

  moderate(id: number): void {
    this.pendingModerationId = id;
    this.comments = this.comments.filter((c) => c.id !== id);
    this.menuId = 0;
    this.notice = true;
  }

  undoModeration(): void {
    this.pendingModerationId = 0;
    this.refresh();
  }

  async confirmModeration(content: string, status: string): Promise<void> {
    const id = this.pendingModerationId;
    if (id === 0) {
      return;
    }
    try {
      const body = {} as Record<string, string>;
      body.content = content;
      body.status = status;
      await wpComRestClient.postV11(`sites/${this.blogId}/comments/${id}`, body);
    } catch (_e) {
      this.state = 'error';
    }
    this.pendingModerationId = 0;
    await this.refresh();
  }
}