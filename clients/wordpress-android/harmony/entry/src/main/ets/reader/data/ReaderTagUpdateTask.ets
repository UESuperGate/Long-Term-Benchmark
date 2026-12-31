import { wpComRestClient } from '../../connectivity/WpComRestClient';
import { ReaderTagStore } from '../../persistence/ReaderTagStore';
import { ReaderTag } from '../model/ReaderTagPage/ReaderTag';

/** Mirrors UpdateTask.TAGS after follow/unfollow blog. */
export class ReaderTagUpdateTask {
  static async scheduleTagsRefresh(): Promise<void> {
    try {
      const response = await wpComRestClient.getV11('read/tags');
      const json = JSON.parse(response.body as string) as Record<string, Object>;
      const tags = json.tags as Array<Record<string, Object>> | undefined;
      if (tags === undefined) {
        return;
      }
      for (let i = 0; i < tags.length; i++) {
        const t = tags[i];
        const tag = new ReaderTag();
        tag.tag_slug = String(t.slug ?? '');
        tag.tag_display_name = String(t.title ?? t.slug ?? '');
        tag.tag_title = String(t.title ?? '');
        tag.is_following = t.subscribed === true || t.is_following === true;
        await ReaderTagStore.upsert(tag);
      }
    } catch (_e) {
      // Non-fatal background refresh.
    }
  }
}