import { wpSiteRestClient } from '../../connectivity/WpSiteRestClient';
import { SiteRecord } from '../../persistence/model/SiteRecord';

export interface WpCategoryRecord {
  id: number;
  name: string;
  parent: number;
  count: number;
}

export interface CategoryIndentedRow {
  categoryId: number;
  name: string;
  level: number;
}

interface CategoryNameParentPayload {
  name: string;
  parent: number;
}

interface CategoryForceDeletePayload {
  force: boolean;
}

interface TagNameDescriptionPayload {
  name: string;
  description: string;
}

interface PerPageQuery {
  per_page: string;
}

interface ForceQuery {
  force: string;
}

function stringQuery(): Record<string, string> {
  return {} as Record<string, string>;
}

export function decodeBasicHtmlEntities(text: string): string {
  return text
    .replace(/&lt;/g, '<')
    .replace(/&gt;/g, '>')
    .replace(/&quot;/g, '"')
    .replace(/&amp;/g, '&')
    .replace(/&nbsp;/g, '\u00A0')
    .replace(/&#(\d+);/g, (_m, code: string) => String.fromCharCode(Number(code)));
}

export class TaxonomyRepository {
  async fetchCategories(site: SiteRecord): Promise<WpCategoryRecord[]> {
    const query = stringQuery();
    query.per_page = '100';
    const response = await wpSiteRestClient.getV2(site, 'categories', query);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw new Error(`categories fetch failed: ${response.statusCode}`);
    }
    const rows = JSON.parse(response.body) as Array<Record<string, Object>>;
    const out: WpCategoryRecord[] = [];
    for (const row of rows) {
      const cat: WpCategoryRecord = {
        id: Number(row['id'] ?? 0),
        name: decodeBasicHtmlEntities(String(row['name'] ?? '')),
        parent: Number(row['parent'] ?? 0),
        count: Number(row['count'] ?? 0)
      };
      out.push(cat);
    }
    return out;
  }

  async createCategory(site: SiteRecord, name: string, parent: number): Promise<WpCategoryRecord> {
    const body: CategoryNameParentPayload = { name: name, parent: parent };
    const response = await wpSiteRestClient.postV2(site, 'categories', body);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw new Error(`create category failed: ${response.statusCode}`);
    }
    const row = JSON.parse(response.body) as Record<string, Object>;
    const created: WpCategoryRecord = {
      id: Number(row['id'] ?? 0),
      name: decodeBasicHtmlEntities(String(row['name'] ?? name)),
      parent: Number(row['parent'] ?? parent),
      count: Number(row['count'] ?? 0)
    };
    return created;
  }

  async updateCategory(site: SiteRecord, id: number, name: string, parent: number): Promise<void> {
    const body: CategoryNameParentPayload = { name: name, parent: parent };
    const response = await wpSiteRestClient.postV2(site, `categories/${id}`, body);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw new Error(`update category failed: ${response.statusCode}`);
    }
  }

  async deleteCategory(site: SiteRecord, id: number): Promise<void> {
    const body: CategoryForceDeletePayload = { force: true };
    const response = await wpSiteRestClient.postV2(site, `categories/${id}`, body);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw new Error(`delete category failed: ${response.statusCode}`);
    }
  }

  async fetchTags(site: SiteRecord): Promise<WpCategoryRecord[]> {
    const tagsQuery = stringQuery();
    tagsQuery.per_page = '100';
    const response = await wpSiteRestClient.getV2(site, 'tags', tagsQuery);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw new Error(`tags fetch failed: ${response.statusCode}`);
    }
    const rows = JSON.parse(response.body) as Array<Record<string, Object>>;
    const out: WpCategoryRecord[] = [];
    for (const row of rows) {
      const tag: WpCategoryRecord = {
        id: Number(row['id'] ?? 0),
        name: decodeBasicHtmlEntities(String(row['name'] ?? '')),
        parent: 0,
        count: Number(row['count'] ?? 0)
      };
      out.push(tag);
    }
    return out;
  }

  async createTag(site: SiteRecord, name: string, description: string): Promise<WpCategoryRecord> {
    const body: TagNameDescriptionPayload = { name: name, description: description };
    const response = await wpSiteRestClient.postV2(site, 'tags', body);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      const bodyText = response.body;
      if (bodyText.indexOf('term_exists') >= 0) {
        throw new Error('term_exists');
      }
      throw new Error(`create tag failed: ${response.statusCode}`);
    }
    const row = JSON.parse(response.body) as Record<string, Object>;
    const created: WpCategoryRecord = {
      id: Number(row['id'] ?? 0),
      name: decodeBasicHtmlEntities(String(row['name'] ?? name)),
      parent: 0,
      count: Number(row['count'] ?? 0)
    };
    return created;
  }

  async updateTag(site: SiteRecord, id: number, name: string, description: string): Promise<void> {
    const body: TagNameDescriptionPayload = { name: name, description: description };
    const response = await wpSiteRestClient.postV2(site, `tags/${id}`, body);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw new Error(`update tag failed: ${response.statusCode}`);
    }
  }

  async deleteTag(site: SiteRecord, id: number): Promise<void> {
    const forceQuery = {} as Record<string, string>;
    forceQuery.force = 'true';
    const response = await wpSiteRestClient.deleteV2(site, `tags/${id}`, forceQuery);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw new Error(`delete tag failed: ${response.statusCode}`);
    }
  }

  buildIndentedList(categories: WpCategoryRecord[]): CategoryIndentedRow[] {
    const byParent = new Map<number, WpCategoryRecord[]>();
    for (const cat of categories) {
      const list = byParent.get(cat.parent) ?? [];
      list.push(cat);
      byParent.set(cat.parent, list);
    }
    const out: CategoryIndentedRow[] = [];
    const walk = (parentId: number, level: number): void => {
      const children = byParent.get(parentId) ?? [];
      for (const child of children) {
        const row: CategoryIndentedRow = { categoryId: child.id, name: child.name, level: level };
        out.push(row);
        walk(child.id, level + 1);
      }
    };
    walk(0, 0);
    return out;
  }
}

export const taxonomyRepository: TaxonomyRepository = new TaxonomyRepository();