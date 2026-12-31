import { hostOf, ReaderBlog } from '../model/ReaderBlogPage/ReaderBlog';
import { ReaderBlogDataSource } from '../model/ReaderBlogPage/ReaderBlogDataSource';
import { ReaderTagUpdateTask } from '../data/ReaderTagUpdateTask';

@ObservedV2
export class ReaderBlogPageViewModel {
  @Trace blogs: ReaderBlog[] = [];
  @Trace loaded: boolean = false;
  @Trace searchFilter: string = '';
  @Trace searchExpanded: boolean = false;
  readonly source: ReaderBlogDataSource = new ReaderBlogDataSource();
  private ignoreNextSearch: boolean = false;

  isEmpty(): boolean {
    return this.loaded && this.blogs.length === 0;
  }

  hasSearchFilter(): boolean {
    return this.searchFilter.length > 0;
  }

  async refreshAsync(): Promise<void> {
    const query: string = this.searchFilter.toLocaleLowerCase();
    const followed: ReaderBlog[] = await this.source.loadFollowedBlogs();
    const matches: ReaderBlog[] = query.length === 0 ? followed : followed.filter((blog: ReaderBlog) =>
      blog.name.toLocaleLowerCase().includes(query) ||
      hostOf(blog.blog_url).toLocaleLowerCase().includes(query));
    this.blogs = matches.slice().sort((a: ReaderBlog, b: ReaderBlog) => {
      const first: string = a.displayTitle().toLocaleLowerCase();
      const second: string = b.displayTitle().toLocaleLowerCase();
      return first < second ? -1 : (first > second ? 1 : 0);
    });
    this.loaded = true;
  }

  refresh(): void {
    this.refreshAsync();
  }

  onResume(restoredQuery: string = ''): void {
    if (restoredQuery.length > 0) {
      this.searchFilter = restoredQuery;
      this.ignoreNextSearch = true;
    }
    this.refreshAsync();
  }

  setSearchFilter(query: string): void {
    if (this.ignoreNextSearch && query.length === 0) {
      this.ignoreNextSearch = false;
      return;
    }
    this.ignoreNextSearch = false;
    if (query !== this.searchFilter) {
      this.searchFilter = query;
      this.refreshAsync();
    }
  }

  expandSearch(): void {
    this.searchExpanded = true;
  }

  collapseSearch(): void {
    this.searchExpanded = false;
    this.setSearchFilter('');
  }

  async toggleFollow(blog: ReaderBlog): Promise<Resource | undefined> {
    if (blog.followRequestRunning) {
      return undefined;
    }
    await this.source.refreshNetwork();
    if (!this.source.networkAvailable) {
      return $r('app.string.no_network_message');
    }
    const follow: boolean = !blog.is_following;
    blog.followRequestRunning = true;
    blog.is_following = follow;
    const succeeded: boolean = await this.source.requestFollow(blog, follow);
    blog.followRequestRunning = false;
    if (succeeded) {
      await ReaderTagUpdateTask.scheduleTagsRefresh();
      return undefined;
    }
    blog.is_following = !follow;
    return follow ? $r('app.string.reader_toast_err_unable_to_follow_blog') :
      $r('app.string.reader_toast_err_unable_to_unfollow_blog');
  }
}