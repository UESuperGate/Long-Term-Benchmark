import { ReaderLikesRepository } from '../data/ReaderLikesRepository';
import { ReaderNetworkGate } from '../data/ReaderNetworkGate';

export interface ReaderLikingUser {
  id: string
  name: string
  domain: string
  avatarUrl: string
  blogId: string
}

export interface ReaderUserListParams {
  blog_id?: string
  post_id?: string
  comment_id?: string
  likeCount?: number
  likedByCurrentUser?: boolean
  isFollowed?: boolean
  users?: ReaderLikingUser[]
}

@ObservedV2
export class ReaderUserListPageViewModel {
  @Trace users: ReaderLikingUser[] = []
  @Trace likeCount: number = 0
  @Trace likedByCurrentUser: boolean = false
  @Trace loaded: boolean = false
  isFollowed: boolean = false
  blogId: string = ''
  postId: string = ''
  commentId: string = ''

  initialize(params: ReaderUserListParams): void {
    this.blogId = params.blog_id ?? ''
    this.postId = params.post_id ?? ''
    this.commentId = params.comment_id ?? ''
    this.isFollowed = params.isFollowed ?? false
    this.likeCount = params.likeCount ?? 0
    this.likedByCurrentUser = params.likedByCurrentUser ?? false
    if (params.users !== undefined) {
      this.users = params.users
      this.loaded = true
      return
    }
    this.loadLikes()
  }

  async loadLikes(): Promise<void> {
    await ReaderNetworkGate.refresh()
    const blog = Number(this.blogId)
    if (this.commentId.length > 0 && Number(this.commentId) > 0) {
      this.users = await ReaderLikesRepository.fetchCommentLikes(blog, Number(this.commentId))
    } else if (this.postId.length > 0) {
      this.users = await ReaderLikesRepository.fetchPostLikes(blog, Number(this.postId))
    }
    this.likeCount = this.users.length
    this.loaded = true
  }
}