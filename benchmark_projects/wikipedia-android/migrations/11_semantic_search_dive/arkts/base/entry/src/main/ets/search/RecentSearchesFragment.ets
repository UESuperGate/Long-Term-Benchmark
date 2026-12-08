import { SearchFragment } from './SearchFragment';

export class RecentSearchesFragment {
  private parentFragment: SearchFragment;

  constructor(parentFragment: SearchFragment) {
    this.parentFragment = parentFragment;
  }

  onItemClick(text: string): void {
    const inst = this.parentFragment.activity.instrument;
    if (inst !== null) {
      const ctx: Record<string, Object | null> = {};
      ctx['query'] = text;
      inst.submitInteraction('click', null, null, 'recent_search', null, ctx);
    }
    this.parentFragment.switchToSearch(text);
  }
}
