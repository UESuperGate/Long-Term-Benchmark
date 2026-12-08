import { SearchFragment } from './SearchFragment';

export class RecentSearchesFragment {
  private parentFragment: SearchFragment;

  constructor(parentFragment: SearchFragment) {
    this.parentFragment = parentFragment;
  }

  onItemClick(text: string): void {
    this.parentFragment.switchToSearch(text);
  }
}
