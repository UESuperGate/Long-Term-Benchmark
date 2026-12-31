import { ReaderPostRecord, ReaderPostStore } from '../../persistence/ReaderPostStore'
import { ReaderPostRepository } from '../../reader/data/ReaderPostRepository'
import { ReaderBlogActions } from '../../reader/data/ReaderBlogActions'
import { ReaderBlog } from '../../reader/model/ReaderBlogPage/ReaderBlog'
import { ReaderNetworkGate } from '../../reader/data/ReaderNetworkGate'

export interface ReaderPagerPost {
  postId: number
  blogId: number
  blogName: string
  title: string
  author: string
  date: string
  featuredImage: string
  excerpt: string
  body: string
  url: string
  comments: string[]
  likes: number
  followed: boolean
  liked: boolean
  saved: boolean
}

export interface ReaderPagerParams {
  postId?: number
  blogId?: number
  posts?: ReaderPagerPost[]
  post?: ReaderPagerPost
  related?: boolean
  url?: string
}

@ObservedV2
export class ReaderPostPagerPageViewModel {
  @Trace posts: ReaderPagerPost[] = []
  @Trace index: number = 0
  @Trace state: string = 'loading'
  @Trace postId: number = 0
  @Trace blogId: number = 0
  @Trace fallbackUrl: string = ''
  @Trace related: boolean = false
  @Trace following: boolean = false
  @Trace liked: boolean = false
  @Trace saved: boolean = false
  @Trace followConversation: boolean = false

  initialize(params: ReaderPagerParams): void {
    this.postId = params.postId ?? 0
    this.blogId = params.blogId ?? 0
    this.fallbackUrl = params.url ?? ''
    this.related = params.related ?? false
    this.posts = params.posts ?? (params.post ? [params.post] : [])
    const selected = this.posts.findIndex((post: ReaderPagerPost) =>
      post.postId === this.postId && post.blogId === this.blogId)
    this.index = selected >= 0 ? selected : 0
    if (this.posts.length > 0) {
      this.state = 'content'
      this.select(this.index)
    } else {
      this.fetchPost()
    }
  }

  async fetchPost(): Promise<void> {
    this.state = 'loading'
    const record = await ReaderPostStore.getPost(this.blogId, this.postId)
    if (record === undefined) {
      await ReaderNetworkGate.refresh()
      await ReaderPostRepository.fetchDiscoverFeed('latest')
      const retry = await ReaderPostStore.getPost(this.blogId, this.postId)
      if (retry === undefined) {
        this.state = 'error'
        return
      }
      this.posts = [ReaderPostPagerPageViewModel.fromRecord(retry)]
    } else {
      this.posts = [ReaderPostPagerPageViewModel.fromRecord(record)]
    }
    this.index = 0
    this.state = 'content'
    this.select(0)
  }

  select(index: number): void {
    this.index = index
    if (this.posts.length > index && index >= 0) {
      const post = this.posts[index]
      this.postId = post.postId
      this.blogId = post.blogId
      this.following = post.followed
      this.liked = post.liked
      this.saved = post.saved
    }
  }

  async toggleLike(): Promise<void> {
    const like = !this.liked
    this.liked = like
    const ok = await ReaderPostRepository.likePost(this.blogId, this.postId, like)
    if (!ok) {
      this.liked = !like
    }
  }

  async toggleFollow(): Promise<void> {
    await ReaderNetworkGate.refresh()
    if (!ReaderNetworkGate.isAvailableSync()) {
      return
    }
    const blog = new ReaderBlog()
    blog.blog_id = this.blogId
    const follow = !this.following
    this.following = follow
    const ok = await ReaderBlogActions.requestFollow(blog, follow)
    if (!ok) {
      this.following = !follow
    }
  }

  private static fromRecord(record: ReaderPostRecord): ReaderPagerPost {
    return {
      postId: record.postId,
      blogId: record.blogId,
      blogName: record.blogName,
      title: record.title,
      author: '',
      date: record.datePublished,
      featuredImage: record.featuredImage,
      excerpt: record.excerpt,
      body: record.excerpt,
      url: '',
      comments: [],
      likes: record.numLikes,
      followed: record.isFollowed,
      liked: record.isLiked,
      saved: false
    }
  }
}