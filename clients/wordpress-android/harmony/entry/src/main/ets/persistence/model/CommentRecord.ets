/** Room Comments table — database_design.md Comments */
export interface CommentRecord {
  id: number;
  remoteCommentId: number;
  remotePostId: number;
  localSiteId: number;
  remoteSiteId: number;
  authorUrl: string;
  authorName: string;
  authorEmail: string;
  authorProfileImageUrl: string;
  authorId: number;
  postTitle: string;
  status: string;
  datePublished: string;
  publishedTimestamp: number;
  content: string;
  url: string;
  hasParent: boolean;
  parentId: number;
  iLike: boolean;
}