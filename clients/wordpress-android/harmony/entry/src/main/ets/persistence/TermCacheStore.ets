import { relationalStore } from '@kit.ArkData';
import { wordPressRdbStore } from './WordPressRdbStore';
import { TermRecord } from './model/TermRecord';

const CREATE_TERM_MODEL: string =
  'CREATE TABLE IF NOT EXISTS TermModel (' +
  'mId INTEGER PRIMARY KEY AUTOINCREMENT,' +
  'localSiteId INTEGER NOT NULL,' +
  'remoteId INTEGER NOT NULL,' +
  'taxonomy TEXT NOT NULL,' +
  'name TEXT NOT NULL,' +
  'slug TEXT NOT NULL,' +
  'description TEXT,' +
  'parent INTEGER NOT NULL,' +
  'hierarchical INTEGER NOT NULL,' +
  'count INTEGER NOT NULL)';

export class TermCacheStore {
  private static tableReady: boolean = false;

  private static async ensureTable(): Promise<relationalStore.RdbStore> {
    const store = await wordPressRdbStore.openStore();
    if (!TermCacheStore.tableReady) {
      await store.executeSql(CREATE_TERM_MODEL);
      TermCacheStore.tableReady = true;
    }
    return store;
  }

  static async listTerms(localSiteId: number, taxonomy: string): Promise<TermRecord[]> {
    const store = await TermCacheStore.ensureTable();
    const predicates = new relationalStore.RdbPredicates('TermModel');
    predicates.equalTo('localSiteId', localSiteId);
    predicates.equalTo('taxonomy', taxonomy);
    const resultSet = await store.query(predicates, [
      'mId', 'localSiteId', 'remoteId', 'taxonomy', 'name', 'slug', 'description', 'parent', 'hierarchical', 'count'
    ]);
    const items: TermRecord[] = [];
    try {
      while (resultSet.goToNextRow()) {
        items.push({
          localId: resultSet.getLong(resultSet.getColumnIndex('mId')),
          localSiteId: resultSet.getLong(resultSet.getColumnIndex('localSiteId')),
          remoteId: resultSet.getLong(resultSet.getColumnIndex('remoteId')),
          taxonomy: resultSet.getString(resultSet.getColumnIndex('taxonomy')),
          name: resultSet.getString(resultSet.getColumnIndex('name')),
          slug: resultSet.getString(resultSet.getColumnIndex('slug')),
          description: resultSet.getString(resultSet.getColumnIndex('description')),
          parent: resultSet.getLong(resultSet.getColumnIndex('parent')),
          hierarchical: resultSet.getLong(resultSet.getColumnIndex('hierarchical')) !== 0,
          count: resultSet.getLong(resultSet.getColumnIndex('count'))
        });
      }
    } finally {
      resultSet.close();
    }
    return items;
  }

  static async replaceAll(localSiteId: number, taxonomy: string, terms: TermRecord[]): Promise<void> {
    const store = await TermCacheStore.ensureTable();
    const deletePred = new relationalStore.RdbPredicates('TermModel');
    deletePred.equalTo('localSiteId', localSiteId);
    deletePred.equalTo('taxonomy', taxonomy);
    await store.delete(deletePred);
    for (let i = 0; i < terms.length; i++) {
      const term = terms[i];
      const row: relationalStore.ValuesBucket = {
        'localSiteId': term.localSiteId,
        'remoteId': term.remoteId,
        'taxonomy': term.taxonomy,
        'name': term.name,
        'slug': term.slug,
        'description': term.description,
        'parent': term.parent,
        'hierarchical': term.hierarchical ? 1 : 0,
        'count': term.count
      };
      await store.insert('TermModel', row);
    }
  }
}