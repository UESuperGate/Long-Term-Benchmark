import { PasswordItem } from '../model/ApplicationPasswordsListPage2/PasswordItem';
import { applicationPasswordListRepository } from '../service/ApplicationPasswordListRepository';
import { AccountSessionStore } from '../../persistence/AccountSessionStore';
import { appPreferencesStore } from '../../persistence/AppPreferencesStore';

const KEY_SORT: string = 'application_passwords_sort';
const KEY_ASC: string = 'application_passwords_asc';

@ObservedV2
export class ApplicationPasswordsListPage2ViewModel {
  @Trace items: PasswordItem[] = [];
  @Trace query: string = '';
  @Trace state: string = 'loading';
  @Trace sort: number = 0;
  @Trace ascending: boolean = true;
  @Trace refreshing: boolean = false;
  private debounceTimer: number = -1;
  private localSiteId: number = -1;

  async initialize(localSiteId: number): Promise<void> {
    this.localSiteId = localSiteId;
    this.sort = await appPreferencesStore.getNumber(KEY_SORT, 0);
    this.ascending = await appPreferencesStore.getBoolean(KEY_ASC, true);
    await this.load();
  }

  async load(): Promise<void> {
    this.state = 'loading';
    const siteId = this.localSiteId > 0 ? this.localSiteId : await AccountSessionStore.getSelectedSiteLocalId();
    const loaded = await applicationPasswordListRepository.fetchForSelectedSite(siteId);
    this.items = loaded;
    this.refresh();
  }

  async pullToRefresh(): Promise<void> {
    this.refreshing = true;
    await this.load();
    this.refreshing = false;
  }

  refresh(): void {
    const visible = this.filtered();
    if (visible.length > 0) {
      this.state = 'loaded';
    } else if (this.query.length > 0) {
      this.state = 'emptySearch';
    } else if (this.items.length === 0 && this.state !== 'loading') {
      this.state = 'error';
    } else {
      this.state = 'empty';
    }
  }

  search(value: string): void {
    this.query = value;
    if (this.debounceTimer !== -1) {
      clearTimeout(this.debounceTimer);
    }
    this.debounceTimer = setTimeout(() => {
      this.refresh();
      this.debounceTimer = -1;
    }, 500);
  }

  clearSearch(): void {
    this.query = '';
    this.refresh();
  }

  async setSort(sortIndex: number, ascending: boolean): Promise<void> {
    this.sort = sortIndex;
    this.ascending = ascending;
    await appPreferencesStore.setNumber(KEY_SORT, sortIndex);
    await appPreferencesStore.setBoolean(KEY_ASC, ascending);
    this.refresh();
  }

  filtered(): PasswordItem[] {
    let result = this.items.filter((item: PasswordItem) =>
      item.name.toLowerCase().includes(this.query.toLowerCase()));
    if (this.sort > 0) {
      const sort = this.sort;
      const ascending = this.ascending;
      result = result.sort((a: PasswordItem, b: PasswordItem) => {
        const aValue = sort === 1 ? a.name : (sort === 2 ? a.created : a.lastUsed);
        const bValue = sort === 1 ? b.name : (sort === 2 ? b.created : b.lastUsed);
        return ascending ? aValue.localeCompare(bValue) : bValue.localeCompare(aValue);
      });
    }
    return result;
  }

  findByUuid(uuid: string): PasswordItem | undefined {
    return this.items.find((item) => item.uuid === uuid);
  }
}