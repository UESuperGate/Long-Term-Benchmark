@ObservedV2
export class ReaderBlog {
  blog_id: number = 0;
  feed_id: number = 0;
  blog_url: string = '';
  feed_url: string = '';
  image_url: string = '';
  name: string = '';
  description: string = '';
  is_private: boolean = false;
  is_jetpack: boolean = false;
  @Trace is_following: boolean = false;
  num_followers: number = 0;
  is_notifications_enabled: boolean = false;
  @Trace followRequestRunning: boolean = false;

  displayTitle(): string {
    if (this.name.length > 0) {
      return this.name;
    }
    return hostOf(this.blog_url);
  }

  displaySubtitle(): string {
    const blogHost: string = hostOf(this.blog_url);
    if (blogHost.length > 0) {
      return blogHost;
    }
    return hostOf(this.feed_url);
  }
}

export function hostOf(url: string): string {
  if (url.length === 0) {
    return '';
  }
  try {
    const normalized: string = url.includes('://') ? url : `https://${url}`;
  const match = normalized.match(/^https?:\/\/([^/?#]+)/i);
    return match && match[1] ? match[1].toLowerCase() : '';
  } catch (_e) {
    return '';
  }
}

export interface ReaderBlogRow {
  blog_id: number;
  feed_id: number;
  blog_url: string;
  feed_url: string;
  image_url: string;
  name: string;
  description: string;
  is_private: boolean;
  is_jetpack: boolean;
  is_following: boolean;
  num_followers: number;
  is_notifications_enabled: boolean;
}

export function blogFromRow(row: ReaderBlogRow): ReaderBlog {
  const blog = new ReaderBlog();
  blog.blog_id = row.blog_id;
  blog.feed_id = row.feed_id;
  blog.blog_url = row.blog_url;
  blog.feed_url = row.feed_url;
  blog.image_url = row.image_url;
  blog.name = row.name;
  blog.description = row.description;
  blog.is_private = row.is_private;
  blog.is_jetpack = row.is_jetpack;
  blog.is_following = row.is_following;
  blog.num_followers = row.num_followers;
  blog.is_notifications_enabled = row.is_notifications_enabled;
  return blog;
}