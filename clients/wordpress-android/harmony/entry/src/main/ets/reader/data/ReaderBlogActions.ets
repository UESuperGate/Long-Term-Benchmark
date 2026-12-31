import { wpComRestClient } from '../../connectivity/WpComRestClient';
import { ReaderBlogInfoStore } from '../../persistence/ReaderBlogInfoStore';
import { ReaderBlog } from '../model/ReaderBlogPage/ReaderBlog';
import { ReaderPostStore } from '../../persistence/ReaderPostStore';

function followSucceeded(body: string, askingToFollow: boolean): boolean {
  if (body.length === 0) {
    return false;
  }
  try {
    const json = JSON.parse(body) as Record<string, Object>;
    if (json.subscribed !== undefined) {
      return json.subscribed === true;
    }
    if (json.following !== undefined) {
      return json.following === true;
    }
    if (json.deleted !== undefined && !askingToFollow) {
      return json.deleted === true;
    }
    return askingToFollow;
  } catch (_e) {
    return false;
  }
}

export class ReaderBlogActions {
  static async requestFollow(blog: ReaderBlog, follow: boolean): Promise<boolean> {
    if (blog.feed_id !== 0 && blog.blog_id === 0) {
      return await ReaderBlogActions.followByFeedUrl(blog, follow);
    }
  if (blog.blog_id === 0) {
      return false;
    }
    await ReaderBlogInfoStore.setFollowedBlogId(blog.blog_id, follow);
    await ReaderPostStore.setFollowStatusForBlog(blog.blog_id, follow);
    const path: string = `sites/${blog.blog_id}/follows/${follow ? 'new' : 'mine/delete'}`;
    const query: Record<string, string> | undefined = follow ? { 'source': 'android' } : undefined;
    try {
      const response = await wpComRestClient.postV11(path, '', query);
      const ok: boolean = response.statusCode >= 200 && response.statusCode < 300 &&
        followSucceeded(response.body as string, follow);
      if (!ok) {
        await ReaderBlogInfoStore.setFollowedBlogId(blog.blog_id, !follow);
        await ReaderPostStore.setFollowStatusForBlog(blog.blog_id, !follow);
      }
      return ok;
    } catch (_e) {
      await ReaderBlogInfoStore.setFollowedBlogId(blog.blog_id, !follow);
      await ReaderPostStore.setFollowStatusForBlog(blog.blog_id, !follow);
      return false;
    }
  }

  private static async followByFeedUrl(blog: ReaderBlog, follow: boolean): Promise<boolean> {
    const feedUrl: string = blog.feed_url.length > 0 ? blog.feed_url : blog.blog_url;
    if (feedUrl.length === 0) {
      return false;
    }
    await ReaderBlogInfoStore.setFollowedFeedId(blog.feed_id, follow);
    const encoded: string = encodeURIComponent(feedUrl);
    const path: string = follow ? 'read/following/mine/new' : 'read/following/mine/delete';
    const query: Record<string, string> = follow ?
      { 'source': 'android', 'url': encoded } : { 'url': encoded };
    try {
      const response = await wpComRestClient.postV11(path, '', query);
      const ok: boolean = response.statusCode >= 200 && response.statusCode < 300 &&
        followSucceeded(response.body as string, follow);
      if (!ok) {
        await ReaderBlogInfoStore.setFollowedFeedId(blog.feed_id, !follow);
      }
      return ok;
    } catch (_e) {
      await ReaderBlogInfoStore.setFollowedFeedId(blog.feed_id, !follow);
      return false;
    }
  }
}