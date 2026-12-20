import { Post } from './Content';

export interface PageHierarchy {
  pages: Post[];
  depths: Record<string, number>;
}

export function pageHierarchy(pages: Post[]): PageHierarchy {
  const byId = new Map<string, Post>();
  const children = new Map<string, Post[]>();
  for (const page of pages) byId.set(page.id, page);
  for (const page of byId.values()) {
    const parent = page.parentId || '';
    const key = parent !== page.id && byId.has(parent) ? parent : '';
    const group = children.get(key) || [];
    group.push(page);
    children.set(key, group);
  }
  const ordered: Post[] = [];
  const depths: Record<string, number> = {};
  const seen = new Set<string>();
  function append(initial: Post): void {
    const stack: Post[] = [initial];
    const levels: number[] = [0];
    while (stack.length) {
      const page = stack.pop()!;
      const depth = levels.pop()!;
      if (seen.has(page.id)) continue;
      seen.add(page.id);
      ordered.push(page);
      depths[page.id] = depth;
      const group = children.get(page.id) || [];
      for (let index = group.length - 1; index >= 0; index--) {
        stack.push(group[index]);
        levels.push(depth + 1);
      }
    }
  }
  for (const root of children.get('') || []) append(root);
  // Preserve access to malformed or cyclic rows returned by the site.
  for (const page of byId.values()) append(page);
  return { pages: ordered, depths };
}
