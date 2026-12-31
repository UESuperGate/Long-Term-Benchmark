import { ReaderDiscoverPost } from '../../reader/viewmodel/ReaderDiscoverTabsPageViewModel'
import { ReaderPostRepository } from '../../reader/data/ReaderPostRepository'
import { ReaderPostRecord, ReaderPostStore } from '../../persistence/ReaderPostStore'
import { ReaderNetworkGate } from '../../reader/data/ReaderNetworkGate'
import { ReaderBlogInfoStore } from '../../persistence/ReaderBlogInfoStore'
import { systemShare } from '@kit.ShareKit'
import { common } from '@kit.AbilityKit'

export interface ReaderPostListParams {
  post_list_type?: string
  source?: string
  feed_id?: number
  blog_id?: number
  tag?: string
  feed_name?: string
  site_url?: string
  site_name?: string
}

@ObservedV2
export class ReaderPostListPageViewModel {
  @Trace listType: string = ''
  @Trace title: string = ''
  @Trace posts: ReaderDiscoverPost[] = []
  @Trace state: string = 'loading'
  source: string = ''
  siteId: number = 0
  tag: string = ''
  url: string = ''
  siteName: string = ''

  initialize(params: ReaderPostListParams): void {
    this.listType = params.post_list_type ?? ''
    this.source = params.source ?? ''
    this.siteId = params.feed_id ? params.feed_id : (params.blog_id ?? 0)
    this.tag = params.tag ?? ''
    this.title = params.feed_id ? (params.feed_name ?? '') : (params.site_name ?? '')
    this.url = params.site_url ?? ''
    this.siteName = params.site_name ?? ''
    this.loadPosts()
  }

  async loadPosts(before?: string): Promise<void> {
    await ReaderNetworkGate.refresh();
    this.state = 'loading';
    try {
      let records: ReaderPostRecord[] = [];
      if (this.listType === 'TAG_PREVIEW' && this.tag.length > 0) {
        records = await ReaderPostRepository.fetchDiscoverFeed('latest', before);
      } else if (this.siteId > 0) {
        records = await ReaderPostRepository.searchPosts(this.siteName || this.url || this.siteId.toString(), 0);
      } else {
        records = await ReaderPostRepository.fetchDiscoverFeed('latest', before);
      }
      this.posts = records.map((r) => ReaderPostStore.toDiscoverPost(r));
      this.state = this.posts.length > 0 ? 'content' : 'empty';
    } catch (_e) {
      this.state = 'error';
    }
  }

  async shareBlog(context: common.UIAbilityContext): Promise<boolean> {
    const blogs = await ReaderBlogInfoStore.listFollowed();
    const blog = blogs.find((b) => b.blog_id === this.siteId);
    const shareUrl = blog?.blog_url ?? this.url;
    if (shareUrl.length === 0) {
      return false;
    }
    const shareData: systemShare.SharedData = new systemShare.SharedData({
      utd: 'general.plain-text',
      content: shareUrl
    });
    const controller: systemShare.ShareController = new systemShare.ShareController(shareData);
    await controller.show(context, { selectionMode: systemShare.SelectionMode.SINGLE });
    return true;
  }
}