import { TermCacheStore } from '../../persistence/TermCacheStore';
import { TermRecord } from '../../persistence/model/TermRecord';

export interface TaxonomyTreeRow {
  id: number;
  name: string;
  level: number;
  parent: number;
}

export class TaxonomyTreeLoader {
  static async loadTree(localSiteId: number, taxonomy: string): Promise<TaxonomyTreeRow[]> {
    const terms = await TermCacheStore.listTerms(localSiteId, taxonomy);
    return TaxonomyTreeLoader.orderHierarchical(terms);
  }

  private static orderHierarchical(terms: TermRecord[]): TaxonomyTreeRow[] {
    const byParent = new Map<number, TermRecord[]>();
    for (let i = 0; i < terms.length; i++) {
      const term = terms[i];
      const parent = term.parent;
      const bucket = byParent.get(parent) ?? [];
      bucket.push(term);
      byParent.set(parent, bucket);
    }
    const rows: TaxonomyTreeRow[] = [];
    TaxonomyTreeLoader.walk(0, 0, byParent, rows);
    return rows;
  }

  private static walk(
    parentId: number, level: number, byParent: Map<number, TermRecord[]>, out: TaxonomyTreeRow[]
  ): void {
    const children = byParent.get(parentId) ?? [];
    children.sort((a: TermRecord, b: TermRecord) => a.name.localeCompare(b.name));
    for (let i = 0; i < children.length; i++) {
      const child = children[i];
      out.push({ id: child.remoteId, name: child.name, level, parent: child.parent });
      TaxonomyTreeLoader.walk(child.remoteId, level + 1, byParent, out);
    }
  }
}