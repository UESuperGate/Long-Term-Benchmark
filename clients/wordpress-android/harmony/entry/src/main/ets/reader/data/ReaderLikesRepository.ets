import { wpComRestClient } from '../../connectivity/WpComRestClient';
import { ReaderLikingUser } from '../viewmodel/ReaderUserListPageViewModel';

export class ReaderLikesRepository {
  static async fetchPostLikes(blogId: number, postId: number): Promise<ReaderLikingUser[]> {
    const response = await wpComRestClient.getV11(`sites/${blogId}/posts/${postId}/likes/`);
    return ReaderLikesRepository.parseUsers(response.body as string);
  }

  static async fetchCommentLikes(blogId: number, commentId: number): Promise<ReaderLikingUser[]> {
    const response = await wpComRestClient.getV11(`sites/${blogId}/comments/${commentId}/likes/`);
    return ReaderLikesRepository.parseUsers(response.body as string);
  }

  private static parseUsers(body: string): ReaderLikingUser[] {
    try {
      const json = JSON.parse(body) as Record<string, Object>;
      const likes = json.likes as Array<Record<string, Object>> | undefined;
      if (likes === undefined) {
        return [];
      }
      const result: ReaderLikingUser[] = [];
      for (let i = 0; i < likes.length; i++) {
        const like = likes[i];
        result.push({
          id: String(like.ID ?? like.id ?? ''),
          name: String(like.name ?? like.display_name ?? ''),
          domain: String(like.URL ?? like.url ?? ''),
          avatarUrl: String(like.avatar_URL ?? ''),
          blogId: String(like.site_ID ?? '')
        });
      }
      return result;
    } catch (_e) {
      return [];
    }
  }
}