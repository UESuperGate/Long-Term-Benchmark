export interface ReaderCommentItem {
  id: number;
  parentId: number;
  level: number;
  author: string;
  authorBlogId: number;
  avatar: ResourceStr;
  date: string;
  text: string;
  isPostAuthor: boolean;
  liked: boolean;
  likes: number;
  pending: boolean;
}

export interface ReaderCommentListArguments {
  blog_id?: number;
  post_id?: number;
  comments?: ReaderCommentItem[];
  loggedIn?: boolean;
  commentsOpen?: boolean;
  canLike?: boolean;
  canModerate?: boolean;
  online?: boolean;
}
