import { CptPostListItem } from '../model/CptFlatPostListPage/CptPostListItem';
import { CptHierarchicalPostItem } from '../model/CptHierarchicalPostListPage/CptHierarchicalPostItem';

const STATUS_TABLE: string[] = ['Published', 'Draft', 'Scheduled'];

/** CptFlatPostListViewModel.kt:50-60 — in-memory sample rows for CPT flat list. */
export function generateCptFlatPostListItems(): CptPostListItem[] {
  const items: CptPostListItem[] = [];
  for (let id = 1; id <= 5; id++) {
    items.push({
      id,
      title: `Post ${id}`,
      excerpt: `This is the post ${id} excerpt...`,
      status: STATUS_TABLE[id % STATUS_TABLE.length]
    });
  }
  return items;
}

/** CptHierarchicalPostListViewModel.kt — fixed hierarchy shown in the spec. */
export function generateCptHierarchicalPostListItems(): CptHierarchicalPostItem[] {
  return [
    { id: 1, title: 'Home', status: 'Published', indent: 0 },
    { id: 2, title: 'About', status: 'Published', indent: 1 },
    { id: 3, title: 'Team', status: 'Published', indent: 2 },
    { id: 4, title: 'Contact', status: 'Published', indent: 1 },
    { id: 5, title: 'Blog', status: 'Draft', indent: 0 }
  ];
}