/**
 * WordPress Android 24.7 redesigned Site Picker (`SiteViewModel` / `ChooseSiteActivity` /
 * `pinnedSiteLocalIds` + `recentSiteLocalIds`), gated behind `sitePickerV2Enabled`
 * so the 24.6 baseline remains untouched by default.
 */

export type SitePickerMode = 'default' | 'simple' | 'wpcom_sites_only';
export type SitePickerActionMode = 'none' | 'pin';

export interface SiteSummaryItem {
  localId: number;
  siteId?: number;
  name: string;
  host?: string;
  wpComAccessible?: boolean;
}

export interface SitePickerSection {
  name: 'pinned' | 'recent' | 'all';
  localIds: number[];
}

export interface SitePickerPrefsState {
  pinnedLocalIds: number[];
  recentLocalIds: number[];
}

export interface SitePickerPrefsPersistence {
  load(): Promise<SitePickerPrefsState>;
  savePinned(localIds: number[]): Promise<void>;
  saveRecent(localIds: number[]): Promise<void>;
}

export interface SitePickerViewState {
  sitePickerV2Enabled: boolean;
  mode: 'selection' | SitePickerMode;
  pickerMode: SitePickerMode;
  actionMode: SitePickerActionMode;
  pickerOpen: boolean;
  searchExpanded: boolean;
  searchQuery: string | null;
  selectedLocalId: number | null;
  orderedRows: number[];
  sections: SitePickerSection[];
  pinControlsVisible: boolean;
  pinEditingVisible: boolean;
  addSiteVisible: boolean;
  rowSelectionEnabled: boolean;
  refreshing: boolean;
  persistedPinnedLocalIds: number[];
  persistedRecentLocalIds: number[];
  selectionOutcome: { status: string; localId: number } | null;
}

export class MemorySitePickerPersistence implements SitePickerPrefsPersistence {
  constructor(private value: SitePickerPrefsState = { pinnedLocalIds: [], recentLocalIds: [] }) {}
  async load(): Promise<SitePickerPrefsState> {
    return {
      pinnedLocalIds: this.value.pinnedLocalIds.slice(),
      recentLocalIds: this.value.recentLocalIds.slice()
    };
  }
  async savePinned(localIds: number[]): Promise<void> { this.value.pinnedLocalIds = localIds.slice(); }
  async saveRecent(localIds: number[]): Promise<void> { this.value.recentLocalIds = localIds.slice(); }
}

/**
 * Group sites into pinned -> recent (deduplicated against pinned) -> alphabetically sorted remaining.
 */
export function groupPickerSites(
  sites: SiteSummaryItem[],
  pinnedIds: number[],
  recentIds: number[],
  mode: SitePickerMode,
  query: string | null
): { orderedRows: number[]; sections: SitePickerSection[] } {
  let pool = sites.slice();
  if (mode === 'wpcom_sites_only') {
    pool = pool.filter((s: SiteSummaryItem) => s.wpComAccessible === true);
  }
  const needle = (query || '').trim().toLowerCase();
  if (needle) {
    pool = pool.filter((s: SiteSummaryItem) =>
      (s.name || '').toLowerCase().includes(needle) || (s.host || '').toLowerCase().includes(needle)
    );
  }
  const byId = new Map<number, SiteSummaryItem>();
  pool.forEach((s: SiteSummaryItem) => byId.set(s.localId, s));

  const seen = new Set<number>();
  const pinnedList: number[] = [];
  pinnedIds.forEach((id: number) => {
    if (byId.has(id) && !seen.has(id)) {
      seen.add(id);
      pinnedList.push(id);
    }
  });

  const recentList: number[] = [];
  recentIds.forEach((id: number) => {
    if (byId.has(id) && !seen.has(id)) {
      seen.add(id);
      recentList.push(id);
    }
  });

  const remaining = pool.filter((s: SiteSummaryItem) => !seen.has(s.localId));
  const allList: number[] = (mode === 'simple'
    ? remaining
    : remaining.slice().sort((a: SiteSummaryItem, b: SiteSummaryItem) => (a.name || '').localeCompare(b.name || '') || (a.localId - b.localId))
  ).map((s: SiteSummaryItem) => s.localId);

  const sections: SitePickerSection[] = [];
  if (pinnedList.length > 0) sections.push({ name: 'pinned', localIds: pinnedList });
  if (recentList.length > 0) sections.push({ name: 'recent', localIds: recentList });
  if (allList.length > 0) sections.push({ name: 'all', localIds: allList });
  return {
    orderedRows: pinnedList.concat(recentList, allList),
    sections
  };
}

export class SitePickerController {
  private pickerMode: SitePickerMode = 'default';
  private actionMode: SitePickerActionMode = 'none';
  private pickerOpen: boolean = false;
  private searchQuery: string | null = null;
  private selectedLocalId: number | null = null;
  private sites: SiteSummaryItem[] = [];
  private pinnedLocalIds: number[] = [];
  private recentLocalIds: number[] = [];
  private refreshing: boolean = false;
  private selectionOutcome: { status: string; localId: number } | null = null;
  private effects: Array<Record<string, Object>> = [];

  constructor(
    private sitePickerV2Enabled: boolean = false,
    private fetchStoreSites: () => Promise<SiteSummaryItem[]>,
    private persistence: SitePickerPrefsPersistence = new MemorySitePickerPersistence()
  ) {}

  private assertV2(): void {
    if (!this.sitePickerV2Enabled) {
      throw new Error('Site Picker v2 (24.7+) is disabled in 24.6 baseline profile');
    }
  }

  recordedEffects(): Array<Record<string, Object>> { return this.effects.slice(); }

  async openPicker(mode: SitePickerMode = 'default', selectedLocalId: number | null = this.selectedLocalId): Promise<SitePickerViewState> {
    this.assertV2();
    this.pickerMode = mode;
    this.pickerOpen = true;
    this.selectionOutcome = null;
    if (selectedLocalId !== null) this.selectedLocalId = selectedLocalId;
    const prefs = await this.persistence.load();
    this.pinnedLocalIds = prefs.pinnedLocalIds.slice();
    this.recentLocalIds = prefs.recentLocalIds.slice();
    this.sites = await this.fetchStoreSites();
    this.effects.push({ name: 'readPinnedAndRecentPreferences' });
    this.effects.push({ name: 'readSites', source: mode === 'wpcom_sites_only' ? 'wpcom_sites' : 'all_sites' });
    return this.viewState();
  }

  async recreatePicker(saved: {
    mode?: SitePickerMode;
    searchQuery?: string | null;
    actionMode?: SitePickerActionMode;
    sites?: SiteSummaryItem[];
  }): Promise<SitePickerViewState> {
    this.assertV2();
    this.pickerMode = saved.mode || 'default';
    this.searchQuery = saved.searchQuery ?? null;
    this.actionMode = saved.actionMode || 'none';
    this.pickerOpen = true;
    const prefs = await this.persistence.load();
    this.pinnedLocalIds = prefs.pinnedLocalIds.slice();
    this.recentLocalIds = prefs.recentLocalIds.slice();
    this.sites = saved.sites ? saved.sites.slice() : await this.fetchStoreSites();
    return this.viewState();
  }

  enterSearchQuery(query: string): SitePickerViewState {
    this.assertV2();
    this.searchQuery = query;
    return this.viewState();
  }

  clearSearch(): SitePickerViewState {
    this.assertV2();
    this.searchQuery = null;
    return this.viewState();
  }

  enterPinMode(): SitePickerViewState {
    this.assertV2();
    this.actionMode = 'pin';
    return this.viewState();
  }

  async togglePin(localId: number): Promise<SitePickerViewState> {
    this.assertV2();
    if (this.pinnedLocalIds.includes(localId)) {
      this.pinnedLocalIds = this.pinnedLocalIds.filter((id: number) => id !== localId);
    } else {
      this.pinnedLocalIds = [localId].concat(this.pinnedLocalIds);
    }
    await this.persistence.savePinned(this.pinnedLocalIds);
    this.effects.push({ name: 'writePinnedPreferences', localIds: this.pinnedLocalIds.slice() });
    return this.viewState();
  }

  async unpinSite(localId: number): Promise<SitePickerViewState> {
    this.assertV2();
    this.pinnedLocalIds = this.pinnedLocalIds.filter((id: number) => id !== localId);
    await this.persistence.savePinned(this.pinnedLocalIds);
    this.effects.push({ name: 'writePinnedPreferences', localIds: this.pinnedLocalIds.slice() });
    return this.viewState();
  }

  async selectSite(localId: number): Promise<SitePickerViewState> {
    this.assertV2();
    if (this.actionMode === 'pin') {
      // In pin editing mode, tapping row body must not select or close picker
      return this.viewState();
    }
    this.selectedLocalId = localId;
    this.recentLocalIds = [localId].concat(this.recentLocalIds.filter((id: number) => id !== localId));
    await this.persistence.saveRecent(this.recentLocalIds);
    this.selectionOutcome = { status: 'selected', localId };
    this.pickerOpen = false;
    this.effects.push({ name: 'writeRecentPreferences', localId });
    return this.viewState();
  }

  longPressSite(_localId: number): SitePickerViewState {
    this.assertV2();
    // 24.7 removes legacy long-press visibility dialog on WP.com sites
    return this.viewState();
  }

  async manualRefresh(): Promise<SitePickerViewState> {
    this.assertV2();
    this.refreshing = true;
    try {
      this.sites = await this.fetchStoreSites();
      this.refreshing = false;
      this.effects.push({ name: 'replaceDisplayedSitesAfterSuccess' });
      return this.viewState();
    } catch (_) {
      this.refreshing = false;
      return this.viewState();
    }
  }

  closePicker(): void {
    this.pickerOpen = false;
  }

  viewState(): SitePickerViewState {
    const grouped = groupPickerSites(this.sites, this.pinnedLocalIds, this.recentLocalIds, this.pickerMode, this.searchQuery);
    const isRestricted = this.pickerMode === 'simple';
    const pinActive = this.actionMode === 'pin';
    return {
      sitePickerV2Enabled: this.sitePickerV2Enabled,
      mode: this.pickerMode === 'default' ? 'selection' : this.pickerMode,
      pickerMode: this.pickerMode,
      actionMode: this.actionMode,
      pickerOpen: this.pickerOpen,
      searchExpanded: this.searchQuery !== null,
      searchQuery: this.searchQuery,
      selectedLocalId: this.selectedLocalId,
      orderedRows: grouped.orderedRows,
      sections: grouped.sections,
      pinControlsVisible: pinActive,
      pinEditingVisible: !isRestricted,
      addSiteVisible: !isRestricted,
      rowSelectionEnabled: !pinActive,
      refreshing: this.refreshing,
      persistedPinnedLocalIds: this.pinnedLocalIds.slice(),
      persistedRecentLocalIds: this.recentLocalIds.slice(),
      selectionOutcome: this.selectionOutcome
    };
  }
}
