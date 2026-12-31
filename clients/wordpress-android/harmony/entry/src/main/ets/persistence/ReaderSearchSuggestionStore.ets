import { relationalStore } from '@kit.ArkData';
import { readerRdbStore } from './ReaderRdbStore';

const TABLE: string = 'tbl_search_suggestions';

export class ReaderSearchSuggestionStore {
  static async list(): Promise<string[]> {
    const store = await readerRdbStore.openStore();
    const sql: string = 'SELECT query_string FROM tbl_search_suggestions ORDER BY date_used DESC';
    const rs = await store.querySql(sql, []);
    const queries: string[] = [];
    try {
      while (rs.goToNextRow()) {
        queries.push(rs.getString(rs.getColumnIndex('query_string')));
      }
    } finally {
      rs.close();
    }
    return queries;
  }

  static async record(query: string): Promise<void> {
    const trimmed = query.trim();
    if (trimmed.length === 0) {
      return;
    }
    const store = await readerRdbStore.openStore();
    const deletePred = new relationalStore.RdbPredicates(TABLE);
    deletePred.equalTo('query_string', trimmed);
    await store.delete(deletePred);
    const bucket: relationalStore.ValuesBucket = {
      'query_string': trimmed,
      'date_used': new Date().toISOString()
    };
    await store.insert(TABLE, bucket);
  }

  static async clearAll(): Promise<void> {
    const store = await readerRdbStore.openStore();
    await store.delete(new relationalStore.RdbPredicates(TABLE));
  }
}