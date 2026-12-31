import { relationalStore } from '@kit.ArkData';
import { SitePluginRecord, WpOrgPluginRecord } from '../plugins/model/PluginRecords';

const CREATE_PLUGIN_MODEL: string =
  'CREATE TABLE IF NOT EXISTS plugin_model (' +
  '_id INTEGER PRIMARY KEY AUTOINCREMENT, LOCAL_SITE_ID INTEGER, NAME TEXT, DISPLAY_NAME TEXT, ' +
  'PLUGIN_URL TEXT, VERSION TEXT, SLUG TEXT, DESCRIPTION TEXT, AUTHOR_NAME TEXT, AUTHOR_URL TEXT, ' +
  'IS_ACTIVE INTEGER, IS_AUTO_UPDATE_ENABLED INTEGER)';

const CREATE_PLUGIN_INFO: string =
  'CREATE TABLE IF NOT EXISTS plugin_info_model (' +
  '_id INTEGER PRIMARY KEY AUTOINCREMENT, NAME TEXT, SLUG TEXT UNIQUE, VERSION TEXT, RATING TEXT, ICON TEXT)';

const CREATE_PLUGIN_DIRECTORY: string =
  'CREATE TABLE IF NOT EXISTS plugin_directory_model (' +
  '_id INTEGER PRIMARY KEY AUTOINCREMENT, SLUG TEXT, DIRECTORY_TYPE TEXT, PAGE INTEGER)';

export class PluginPersistence {
  async ensureTables(store: relationalStore.RdbStore): Promise<void> {
    await store.executeSql(CREATE_PLUGIN_MODEL);
    await store.executeSql(CREATE_PLUGIN_INFO);
    await store.executeSql(CREATE_PLUGIN_DIRECTORY);
  }

  async deleteSitePlugins(store: relationalStore.RdbStore, localSiteId: number): Promise<void> {
    const predicates = new relationalStore.RdbPredicates('plugin_model');
    predicates.equalTo('LOCAL_SITE_ID', localSiteId);
    await store.delete(predicates);
  }

  async insertSitePlugin(store: relationalStore.RdbStore, record: SitePluginRecord): Promise<number> {
    const row: relationalStore.ValuesBucket = {
      'LOCAL_SITE_ID': record.localSiteId,
      'NAME': record.name,
      'DISPLAY_NAME': record.displayName,
      'PLUGIN_URL': record.pluginUrl,
      'VERSION': record.version,
      'SLUG': record.slug,
      'DESCRIPTION': record.description,
      'AUTHOR_NAME': record.authorName,
      'AUTHOR_URL': record.authorUrl,
      'IS_ACTIVE': record.isActive ? 1 : 0,
      'IS_AUTO_UPDATE_ENABLED': record.isAutoUpdateEnabled ? 1 : 0
    };
    return await store.insert('plugin_model', row);
  }

  async listSitePlugins(store: relationalStore.RdbStore, localSiteId: number): Promise<SitePluginRecord[]> {
    const predicates = new relationalStore.RdbPredicates('plugin_model');
    predicates.equalTo('LOCAL_SITE_ID', localSiteId);
    const resultSet = await store.query(predicates);
    const items: SitePluginRecord[] = [];
    try {
      while (resultSet.goToNextRow()) {
        items.push({
          localId: resultSet.getLong(resultSet.getColumnIndex('_id')),
          localSiteId: resultSet.getLong(resultSet.getColumnIndex('LOCAL_SITE_ID')),
          name: resultSet.getString(resultSet.getColumnIndex('NAME')),
          displayName: resultSet.getString(resultSet.getColumnIndex('DISPLAY_NAME')),
          slug: resultSet.getString(resultSet.getColumnIndex('SLUG')),
          version: resultSet.getString(resultSet.getColumnIndex('VERSION')),
          description: resultSet.getString(resultSet.getColumnIndex('DESCRIPTION')),
          authorName: resultSet.getString(resultSet.getColumnIndex('AUTHOR_NAME')),
          authorUrl: resultSet.getString(resultSet.getColumnIndex('AUTHOR_URL')),
          pluginUrl: resultSet.getString(resultSet.getColumnIndex('PLUGIN_URL')),
          iconUrl: '',
          isActive: resultSet.getLong(resultSet.getColumnIndex('IS_ACTIVE')) === 1,
          isAutoUpdateEnabled: resultSet.getLong(resultSet.getColumnIndex('IS_AUTO_UPDATE_ENABLED')) === 1
        });
      }
    } finally {
      resultSet.close();
    }
    items.sort((a: SitePluginRecord, b: SitePluginRecord) =>
      a.displayName.localeCompare(b.displayName));
    return items;
  }

  async getSitePluginBySlug(store: relationalStore.RdbStore, localSiteId: number,
    slug: string): Promise<SitePluginRecord | undefined> {
    const predicates = new relationalStore.RdbPredicates('plugin_model');
    predicates.equalTo('LOCAL_SITE_ID', localSiteId).equalTo('SLUG', slug);
    const resultSet = await store.query(predicates);
    try {
      if (resultSet.goToFirstRow()) {
        return {
          localId: resultSet.getLong(resultSet.getColumnIndex('_id')),
          localSiteId: resultSet.getLong(resultSet.getColumnIndex('LOCAL_SITE_ID')),
          name: resultSet.getString(resultSet.getColumnIndex('NAME')),
          displayName: resultSet.getString(resultSet.getColumnIndex('DISPLAY_NAME')),
          slug: resultSet.getString(resultSet.getColumnIndex('SLUG')),
          version: resultSet.getString(resultSet.getColumnIndex('VERSION')),
          description: resultSet.getString(resultSet.getColumnIndex('DESCRIPTION')),
          authorName: resultSet.getString(resultSet.getColumnIndex('AUTHOR_NAME')),
          authorUrl: resultSet.getString(resultSet.getColumnIndex('AUTHOR_URL')),
          pluginUrl: resultSet.getString(resultSet.getColumnIndex('PLUGIN_URL')),
          iconUrl: '',
          isActive: resultSet.getLong(resultSet.getColumnIndex('IS_ACTIVE')) === 1,
          isAutoUpdateEnabled: resultSet.getLong(resultSet.getColumnIndex('IS_AUTO_UPDATE_ENABLED')) === 1
        };
      }
      return undefined;
    } finally {
      resultSet.close();
    }
  }

  async deleteSitePluginBySlug(store: relationalStore.RdbStore, localSiteId: number, slug: string): Promise<void> {
    const predicates = new relationalStore.RdbPredicates('plugin_model');
    predicates.equalTo('LOCAL_SITE_ID', localSiteId).equalTo('SLUG', slug);
    await store.delete(predicates);
  }

  async upsertWpOrgInfo(store: relationalStore.RdbStore, slug: string, name: string, version: string,
    rating: string, icon: string): Promise<void> {
    const predicates = new relationalStore.RdbPredicates('plugin_info_model');
    predicates.equalTo('SLUG', slug);
    await store.delete(predicates);
    await store.insert('plugin_info_model', {
      'NAME': name,
      'SLUG': slug,
      'VERSION': version,
      'RATING': rating,
      'ICON': icon
    });
  }

  async replaceDirectoryPage(store: relationalStore.RdbStore, directoryType: string, page: number,
    slugs: string[], replaceAll: boolean): Promise<void> {
    if (replaceAll && page <= 1) {
      const del = new relationalStore.RdbPredicates('plugin_directory_model');
      del.equalTo('DIRECTORY_TYPE', directoryType);
      await store.delete(del);
    }
    for (let i = 0; i < slugs.length; i++) {
      await store.insert('plugin_directory_model', {
        'SLUG': slugs[i],
        'DIRECTORY_TYPE': directoryType,
        'PAGE': page
      });
    }
  }

  async listDirectorySlugs(store: relationalStore.RdbStore, directoryType: string): Promise<string[]> {
    const predicates = new relationalStore.RdbPredicates('plugin_directory_model');
    predicates.equalTo('DIRECTORY_TYPE', directoryType);
    predicates.orderByAsc('_id');
    const resultSet = await store.query(predicates, ['SLUG']);
    const slugs: string[] = [];
    try {
      while (resultSet.goToNextRow()) {
        slugs.push(resultSet.getString(resultSet.getColumnIndex('SLUG')));
      }
    } finally {
      resultSet.close();
    }
    return slugs;
  }

  async getWpOrgIcons(store: relationalStore.RdbStore, slugs: string[]): Promise<Map<string, string>> {
    const icons = new Map<string, string>();
    for (let i = 0; i < slugs.length; i++) {
      const predicates = new relationalStore.RdbPredicates('plugin_info_model');
      predicates.equalTo('SLUG', slugs[i]);
      const resultSet = await store.query(predicates, ['SLUG', 'ICON', 'NAME', 'VERSION', 'RATING']);
      try {
        if (resultSet.goToFirstRow()) {
          icons.set(slugs[i], resultSet.getString(resultSet.getColumnIndex('ICON')));
        }
      } finally {
        resultSet.close();
      }
    }
    return icons;
  }
}

export const pluginPersistence: PluginPersistence = new PluginPersistence();