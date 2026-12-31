import { relationalStore } from '@kit.ArkData';
import { readerRdbStore } from './ReaderRdbStore';
import { ReaderTag } from '../reader/model/ReaderTagPage/ReaderTag';

const TABLE: string = 'tbl_tags';

export class ReaderTagStore {
  static async listFollowed(): Promise<ReaderTag[]> {
    const store = await readerRdbStore.openStore();
    const sql: string =
      'SELECT tag_slug, tag_type, tag_display_name, tag_title, endpoint, is_following FROM tbl_tags ' +
      'WHERE is_following!=0 ORDER BY tag_display_name COLLATE NOCASE';
    const rs = await store.querySql(sql, []);
    const tags: ReaderTag[] = [];
    try {
      while (rs.goToNextRow()) {
        const tag = new ReaderTag();
        tag.tag_slug = rs.getString(rs.getColumnIndex('tag_slug'));
        tag.tag_type = rs.getLong(rs.getColumnIndex('tag_type'));
        tag.tag_display_name = rs.getString(rs.getColumnIndex('tag_display_name'));
        tag.tag_title = rs.getString(rs.getColumnIndex('tag_title'));
        tag.endpoint = rs.getString(rs.getColumnIndex('endpoint'));
        tag.is_following = rs.getLong(rs.getColumnIndex('is_following')) !== 0;
        tags.push(tag);
      }
    } finally {
      rs.close();
    }
    return tags;
  }

  static async setFollowing(slug: string, tagType: number, following: boolean): Promise<void> {
    const store = await readerRdbStore.openStore();
    const values: relationalStore.ValuesBucket = { 'is_following': following ? 1 : 0 };
    const predicates = new relationalStore.RdbPredicates(TABLE);
    predicates.equalTo('tag_slug', slug);
    predicates.equalTo('tag_type', tagType);
    await store.update(values, predicates);
  }

  static async upsert(tag: ReaderTag): Promise<void> {
    const store = await readerRdbStore.openStore();
    const bucket: relationalStore.ValuesBucket = {
      'tag_slug': tag.tag_slug,
      'tag_type': tag.tag_type,
      'tag_display_name': tag.tag_display_name,
      'tag_title': tag.tag_title,
      'endpoint': tag.endpoint,
      'is_following': tag.is_following ? 1 : 0
    };
    await store.insert(TABLE, bucket, relationalStore.ConflictResolution.ON_CONFLICT_REPLACE);
  }
}