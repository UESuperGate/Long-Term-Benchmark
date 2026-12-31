import { ReaderBlogInfoStore } from '../../../persistence/ReaderBlogInfoStore';
import { ReaderBlogActions } from '../../data/ReaderBlogActions';
import { ReaderNetworkGate } from '../../data/ReaderNetworkGate';
import { ReaderBlog } from './ReaderBlog';

export class ReaderBlogDataSource {
  get networkAvailable(): boolean {
    return ReaderNetworkGate.isAvailableSync();
  }

  async refreshNetwork(): Promise<void> {
    await ReaderNetworkGate.refresh();
  }

  getFollowedBlogs(): ReaderBlog[] {
    // Sync read is scheduled on background in the view model via async wrapper.
    return [];
  }

  async loadFollowedBlogs(): Promise<ReaderBlog[]> {
    await ReaderNetworkGate.refresh();
    return await ReaderBlogInfoStore.listFollowed();
  }

  async requestFollow(blog: ReaderBlog, follow: boolean): Promise<boolean> {
    return await ReaderBlogActions.requestFollow(blog, follow);
  }
}

/** @deprecated Preview helper — call from tests only. */
export class ReaderBlogMockSource extends ReaderBlogDataSource {
  private sampleEnabled: boolean = false;

  useSampleBlogs(): void {
    this.sampleEnabled = true;
  }

  override async loadFollowedBlogs(): Promise<ReaderBlog[]> {
    if (!this.sampleEnabled) {
      return await super.loadFollowedBlogs();
    }
    const blog = new ReaderBlog();
    blog.blog_id = 1;
    blog.name = 'Sample Blog';
    blog.blog_url = 'https://sample.wordpress.com';
    blog.is_following = true;
    return [blog];
  }
}