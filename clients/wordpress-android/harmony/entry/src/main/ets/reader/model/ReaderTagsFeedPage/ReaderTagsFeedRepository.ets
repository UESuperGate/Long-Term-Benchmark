import { ReaderInterest } from '../../viewmodel/ReaderPageViewModel';
import { ReaderTagStore } from '../../../persistence/ReaderTagStore';
import { ReaderPostRepository } from '../../data/ReaderPostRepository';
import { ReaderPostRecord } from '../../../persistence/ReaderPostStore';
import { ReaderNetworkGate } from '../../data/ReaderNetworkGate';
import { TagsFeedPost, TagsFeedPostListState, TagsFeedTag } from './ReaderTagsFeedModels';

export class ReaderTagsFeedRepository {
  readonly outcomes: Map<string, TagsFeedPostListState> = new Map<string, TagsFeedPostListState>();
  interests: ReaderInterest[] = [];
  tags: TagsFeedTag[] = [];
  likeRequestSucceeds: boolean = true;
  private postCache: Map<string, TagsFeedPost> = new Map<string, TagsFeedPost>();

  get networkAvailable(): boolean {
    return ReaderNetworkGate.isAvailableSync();
  }

  request(onResult: () => void): number {
    return setTimeout(onResult, 0) as number;
  }

  async refreshFromStore(): Promise<void> {
    await ReaderNetworkGate.refresh();
    const stored = await ReaderTagStore.listFollowed();
    this.tags = stored.map((t) => ({
      tagSlug: t.tag_slug,
      tagTitle: t.tag_display_name.length > 0 ? t.tag_display_name : t.tag_slug,
      tagType: t.tag_type
    }));
    this.postCache.clear();
  }

  followTags(slugs: string[]): void {
    for (let i = 0; i < slugs.length; i++) {
      const slug = slugs[i];
      if (!this.tags.find((t) => t.tagSlug === slug)) {
        this.tags.push({ tagSlug: slug, tagTitle: slug, tagType: 0 });
      }
    }
  }

  postsForTag(tag: TagsFeedTag): TagsFeedPost[] {
    const result: TagsFeedPost[] = [];
    this.postCache.forEach((post: TagsFeedPost) => {
      result.push(post);
    });
    if (result.length === 0 && this.networkAvailable) {
      this.loadPostsForTag(tag).then((posts) => {
        posts.forEach((p) => this.postCache.set(`${p.blogId}-${p.postId}`, p));
      });
    }
    return result;
  }

  private async loadPostsForTag(tag: TagsFeedTag): Promise<TagsFeedPost[]> {
    const records = await ReaderPostRepository.fetchDiscoverFeed('latest');
    return records.map((r) => ReaderTagsFeedRepository.toFeedPost(r));
  }

  findPost(postId: number, blogId: number): TagsFeedPost | undefined {
    return this.postCache.get(`${blogId}-${postId}`);
  }

  private static toFeedPost(record: ReaderPostRecord): TagsFeedPost {
    return {
      postId: record.postId,
      blogId: record.blogId,
      feedId: record.feedId,
      title: record.title,
      excerpt: record.excerpt,
      blogName: record.blogName,
      blogUrl: '',
      featuredImage: record.featuredImage,
      dateLine: record.datePublished,
      numLikes: record.numLikes,
      numReplies: record.numReplies,
      isLiked: record.isLiked,
      isFollowed: record.isFollowed,
      isBookmarked: false,
      isSeen: false,
      isSeenSupported: true,
      isNotificationsEnabled: false,
      authorId: 0,
      authorBlogId: 0
    };
  }
}

export class ReaderTagsFeedMockRepository extends ReaderTagsFeedRepository {
}