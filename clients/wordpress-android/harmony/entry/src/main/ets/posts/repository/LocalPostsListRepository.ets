import { relationalStore } from '@kit.ArkData';
import { wordPressRdbStore, LocalPostSummaryRow } from '../../persistence/WordPressRdbStore';

export interface PostListRow {
  localId: number;
  title: string;
  status: string;
}

const STATUS_BY_TAB: string[][] = [
  ['publish', 'published'],
  ['draft'],
  ['future', 'scheduled'],
  ['trash', 'trashed']
];

export class LocalPostsListRepository {
  static async listForTab(localSiteId: number, tabIndex: number): Promise<PostListRow[]> {
    const accepted = STATUS_BY_TAB[tabIndex] ?? STATUS_BY_TAB[0];
    const store = await wordPressRdbStore.openStore();
    const predicates = new relationalStore.RdbPredicates('local_posts');
    predicates.equalTo('local_site_id', localSiteId);
    predicates.equalTo('is_page', 0);
    const resultSet = await store.query(predicates,
      ['local_id', 'title', 'status', 'is_page', 'date_locally_changed']);
    const rows: PostListRow[] = [];
    try {
      while (resultSet.goToNextRow()) {
        const status = resultSet.getString(resultSet.getColumnIndex('status')).toLowerCase();
        if (!accepted.some((candidate: string) => status === candidate)) {
          continue;
        }
        rows.push({
          localId: resultSet.getLong(resultSet.getColumnIndex('local_id')),
          title: resultSet.getString(resultSet.getColumnIndex('title')),
          status: resultSet.getString(resultSet.getColumnIndex('status'))
        });
      }
    } finally {
      resultSet.close();
    }
    return rows;
  }

  static async search(localSiteId: number, query: string): Promise<PostListRow[]> {
    if (query.trim().length < 2) {
      return [];
    }
    const store = await wordPressRdbStore.openStore();
    const predicates = new relationalStore.RdbPredicates('local_posts');
    predicates.equalTo('local_site_id', localSiteId);
    predicates.equalTo('is_page', 0);
    const resultSet = await store.query(predicates, ['local_id', 'title', 'status']);
    const needle = query.toLowerCase();
    const rows: PostListRow[] = [];
    try {
      while (resultSet.goToNextRow()) {
        const title = resultSet.getString(resultSet.getColumnIndex('title'));
        if (title.toLowerCase().indexOf(needle) < 0) {
          continue;
        }
        rows.push({
          localId: resultSet.getLong(resultSet.getColumnIndex('local_id')),
          title,
          status: resultSet.getString(resultSet.getColumnIndex('status'))
        });
      }
    } finally {
      resultSet.close();
    }
    return rows;
  }

  static mapSummary(row: LocalPostSummaryRow): PostListRow {
    return { localId: row.localId, title: row.title, status: row.status };
  }

  static async listPages(localSiteId: number, query: string = ''): Promise<PostListRow[]> {
    const store = await wordPressRdbStore.openStore();
    const predicates = new relationalStore.RdbPredicates('local_posts');
    predicates.equalTo('local_site_id', localSiteId);
    predicates.equalTo('is_page', 1);
    const resultSet = await store.query(predicates, ['local_id', 'title', 'status']);
    const needle = query.trim().toLowerCase();
    const rows: PostListRow[] = [];
    try {
      while (resultSet.goToNextRow()) {
        const title = resultSet.getString(resultSet.getColumnIndex('title'));
        if (needle.length > 0 && title.toLowerCase().indexOf(needle) < 0) {
          continue;
        }
        rows.push({
          localId: resultSet.getLong(resultSet.getColumnIndex('local_id')),
          title,
          status: resultSet.getString(resultSet.getColumnIndex('status'))
        });
      }
    } finally {
      resultSet.close();
    }
    return rows;
  }
}