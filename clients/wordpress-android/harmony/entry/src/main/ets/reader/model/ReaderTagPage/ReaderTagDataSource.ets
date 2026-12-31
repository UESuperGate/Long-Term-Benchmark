import { ReaderTagStore } from '../../../persistence/ReaderTagStore';
import { ReaderNetworkGate } from '../../data/ReaderNetworkGate';
import { wpComRestClient } from '../../../connectivity/WpComRestClient';
import { ReaderTag } from './ReaderTag';

export class ReaderTagDataSource {
  get networkAvailable(): boolean {
    return ReaderNetworkGate.isAvailableSync();
  }

  async loadFollowedTags(): Promise<ReaderTag[]> {
    await ReaderNetworkGate.refresh();
    return await ReaderTagStore.listFollowed();
  }

  async requestToggleFollow(tag: ReaderTag, follow: boolean): Promise<boolean> {
    const path = follow ? 'read/tags/follow' : 'read/tags/mine/delete';
    const body = follow ? { 'slug': tag.tag_slug } : undefined;
    const query = follow ? undefined : { 'slug': tag.tag_slug };
    try {
      const response = await wpComRestClient.postV11(path, body ?? '', query);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        tag.is_following = follow;
        await ReaderTagStore.setFollowing(tag.tag_slug, tag.tag_type, follow);
        return true;
      }
    } catch (_e) {
      // fall through
    }
    return false;
  }
}

export class ReaderTagMockSource extends ReaderTagDataSource {
  private samples: boolean = false;

  useSampleTags(): void {
    this.samples = true;
  }

  override async loadFollowedTags(): Promise<ReaderTag[]> {
    if (!this.samples) {
      return await super.loadFollowedTags();
    }
    const tag = new ReaderTag();
    tag.tag_slug = 'wordpress';
    tag.tag_display_name = 'WordPress';
    tag.is_following = true;
    return [tag];
  }
}