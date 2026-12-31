import { relationalStore } from '@kit.ArkData';
import { wordPressRdbStore } from '../../persistence/WordPressRdbStore';
import { HistoryDiff, HistoryRevision } from '../model/HistoryDetailContainerPage/HistoryRevision';

const CREATE_REVISION: string =
  'CREATE TABLE IF NOT EXISTS post_revisions (' +
  'revision_id INTEGER NOT NULL, post_id INTEGER NOT NULL, site_id INTEGER NOT NULL,' +
  'time_span TEXT, post_title TEXT, post_content TEXT,' +
  'total_additions INTEGER, total_deletions INTEGER,' +
  'title_diffs_json TEXT, content_diffs_json TEXT,' +
  'PRIMARY KEY (revision_id, post_id, site_id))';

export class PostRevisionRepository {
  private static ready: boolean = false;

  private static async ensureTable(): Promise<relationalStore.RdbStore> {
    const store = await wordPressRdbStore.openStore();
    if (!PostRevisionRepository.ready) {
      await store.executeSql(CREATE_REVISION);
      PostRevisionRepository.ready = true;
    }
    return store;
  }

  static async loadRevisionsInOrder(
    siteId: number, postId: number, revisionIds: number[], current: HistoryRevision
  ): Promise<HistoryRevision[]> {
    const ordered: HistoryRevision[] = [];
    const store = await PostRevisionRepository.ensureTable();
    for (let i = 0; i < revisionIds.length; i++) {
      const revisionId = revisionIds[i];
      const fromDb = await PostRevisionRepository.queryOne(store, siteId, postId, revisionId);
      if (fromDb !== undefined) {
        ordered.push(fromDb);
      }
    }
    if (ordered.findIndex((item: HistoryRevision) => item.revisionId === current.revisionId) < 0) {
      ordered.push(current);
    }
    if (ordered.length === 0) {
      return [current];
    }
    return ordered;
  }

  private static async queryOne(
    store: relationalStore.RdbStore, siteId: number, postId: number, revisionId: number
  ): Promise<HistoryRevision | undefined> {
    const predicates = new relationalStore.RdbPredicates('post_revisions');
    predicates.equalTo('site_id', siteId);
    predicates.equalTo('post_id', postId);
    predicates.equalTo('revision_id', revisionId);
    const resultSet = await store.query(predicates, [
      'revision_id', 'time_span', 'post_title', 'post_content', 'total_additions', 'total_deletions',
      'title_diffs_json', 'content_diffs_json'
    ]);
    try {
      if (resultSet.goToFirstRow()) {
        return {
          revisionId: resultSet.getLong(resultSet.getColumnIndex('revision_id')),
          timeSpan: resultSet.getString(resultSet.getColumnIndex('time_span')),
          postTitle: resultSet.getString(resultSet.getColumnIndex('post_title')),
          postContent: resultSet.getString(resultSet.getColumnIndex('post_content')),
          totalAdditions: resultSet.getLong(resultSet.getColumnIndex('total_additions')),
          totalDeletions: resultSet.getLong(resultSet.getColumnIndex('total_deletions')),
          titleDiffs: PostRevisionRepository.parseDiffs(
            resultSet.getString(resultSet.getColumnIndex('title_diffs_json'))),
          contentDiffs: PostRevisionRepository.parseDiffs(
            resultSet.getString(resultSet.getColumnIndex('content_diffs_json')))
        };
      }
    } finally {
      resultSet.close();
    }
    return undefined;
  }

  private static parseDiffs(json: string): HistoryDiff[] {
    if (json.length === 0) {
      return [];
    }
    try {
      return JSON.parse(json) as HistoryDiff[];
    } catch (_) {
      return [];
    }
  }
}