import { common } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';
import { SitePickerEffect, SitePickerInput, SitePickerLeaf } from '../integration/SitePickerPageIntegration';

interface Site { localId: number; name: string; host: string; wpComAccessible: boolean; }
interface Section { name: string; localIds: number[]; }
function copy(value: Record<string, Object>): Record<string, Object> {
  return JSON.parse(JSON.stringify(value)) as Record<string, Object>;
}
function numbers(value: Object | undefined): number[] { return Array.isArray(value) ? value as number[] : []; }

/** Pinned/recent/all ordering follows SiteViewModel.sortSites; preferences contain identities, never rows. */
export class SitePickerStore {
  private state: Record<string, Object> = {};
  private persistence: Record<string, Object> = {};
  private sites: Site[] = [];
  private leaf: SitePickerLeaf;
  private prefs: preferences.Preferences;
  private constructor(prefs: preferences.Preferences, input: SitePickerInput) { this.prefs = prefs; this.leaf = input.leaf; }

  static async create(context: common.UIAbilityContext, input: SitePickerInput, initialize: boolean): Promise<SitePickerStore> {
    const prefs = await preferences.getPreferences(context, 'wordpress_site_picker');
    const store = new SitePickerStore(prefs, input);
    if (initialize) {
      await prefs.clear();
      store.state = copy(input.state);
      store.persistence = copy(input.persistence);
      if (store.persistence['persistedRecentLocalIds'] === undefined && input.state['activeLocalId'] !== undefined)
        store.persistence['persistedRecentLocalIds'] = [input.state['activeLocalId'] as number];
      store.setSites(input.state['storeSites'] ?? input.state['rows'] ?? input.state['orderedRows']);
      if (store.sites.length === 0 && input.state['site'] !== undefined) {
        const active = input.state['activeLocalId'] as number;
        store.setSites([active, input.state['site']]);
      }
      store.state['pickerOpen'] = input.state['pickerOpen'] ?? true;
      store.state['actionMode'] = input.state['actionMode'] ?? 'none';
      store.state['searchQuery'] = input.state['searchQuery'] ?? input.state['activeSearchQuery'] ?? '';
      store.regroup();
      await store.persist();
    } else {
      store.state = JSON.parse(await prefs.get('state', '{}') as string) as Record<string, Object>;
      store.persistence = JSON.parse(await prefs.get('persistence', '{}') as string) as Record<string, Object>;
      store.sites = JSON.parse(await prefs.get('sites', '[]') as string) as Site[];
    }
    return store;
  }
  currentState(): Record<string, Object> { return copy(this.state); }
  currentPersistence(): Record<string, Object> { return copy(this.persistence); }
  private setSites(value: Object | undefined): void {
    const rows = Array.isArray(value) ? value as Object[] : [];
    this.sites = rows.map((row: Object): Site => {
      if (typeof row === 'number') return { localId: row, name: `Site ${row}`, host: '', wpComAccessible: true };
      const record = row as Record<string, Object>;
      return { localId: record['localId'] as number, name: (record['name'] as string) ?? `Site ${record['localId']}`,
        host: (record['host'] as string) ?? '', wpComAccessible: record['wpComAccessible'] !== false };
    });
  }
  private regroup(): void {
    const mode = this.state['mode'] as string;
    const query = String(this.state['searchQuery'] ?? '').trim().toLowerCase();
    const available = this.sites.filter((site: Site): boolean => (mode !== 'wpcom_sites_only' || site.wpComAccessible) &&
      (query.length === 0 || site.name.toLowerCase().includes(query) || site.host.toLowerCase().includes(query)));
    const pinned = numbers(this.persistence['persistedPinnedLocalIds']);
    const recent = numbers(this.persistence['persistedRecentLocalIds']);
    const present = available.map((site: Site): number => site.localId);
    const pinIds = pinned.filter((id: number, index: number): boolean => present.includes(id) && pinned.indexOf(id) === index);
    const recentIds = recent.filter((id: number, index: number): boolean => present.includes(id) && !pinIds.includes(id) && recent.indexOf(id) === index);
    const rest = available.filter((site: Site): boolean => !pinIds.includes(site.localId) && !recentIds.includes(site.localId));
    rest.sort((a: Site, b: Site): number => (a.name || a.host).localeCompare(b.name || b.host));
    const sections: Section[] = [];
    if (pinIds.length > 0) sections.push({ name: 'pinned', localIds: pinIds });
    if (recentIds.length > 0) sections.push({ name: 'recent', localIds: recentIds });
    if (rest.length > 0) sections.push({ name: 'all', localIds: rest.map((site: Site): number => site.localId) });
    this.state['sections'] = sections;
    this.state['orderedRows'] = pinIds.concat(recentIds, rest.map((site: Site): number => site.localId));
    this.state['visibleLocalIds'] = this.state['orderedRows'];
    this.state['persistedPinnedLocalIds'] = pinned.slice();
    this.state['persistedRecentLocalIds'] = recent.slice();
    this.state['pinEditingVisible'] = mode !== 'simple';
    this.state['addSiteVisible'] = mode !== 'simple';
    this.state['pinControlsVisible'] = this.state['actionMode'] === 'pin' && mode !== 'simple';
    this.state['rowSelectionEnabled'] = this.state['actionMode'] !== 'pin';
    this.state['searchExpanded'] = query.length > 0;
  }
  private async persist(): Promise<void> {
    await this.prefs.put('state', JSON.stringify(this.state));
    await this.prefs.put('persistence', JSON.stringify(this.persistence));
    await this.prefs.put('sites', JSON.stringify(this.sites));
    await this.prefs.flush();
  }
  private async emit(effect: SitePickerEffect): Promise<void> { await this.leaf.emit(effect); }
  async invoke(name: string, event: Record<string, Object>): Promise<void> {
    if (name === 'enterSearchQuery') { this.state['searchQuery'] = event['query']; this.regroup(); }
    else if (name === 'clearSearch') {
      this.state['searchQuery'] = ''; this.regroup();
      await this.emit({ name: 'readSites', source: 'all_sites' });
    } else if (name === 'enterPinMode') {
      if (this.state['mode'] !== 'simple') this.state['actionMode'] = 'pin';
      this.regroup();
    } else if (name === 'togglePin' || name === 'unpinSite') {
      if (this.state['actionMode'] === 'pin' && this.state['mode'] !== 'simple') {
        const id = event['localId'] as number;
        const pinned = numbers(this.persistence['persistedPinnedLocalIds']).slice();
        const index = pinned.indexOf(id);
        if (index >= 0) pinned.splice(index, 1); else if (name === 'togglePin') pinned.push(id);
        this.persistence['persistedPinnedLocalIds'] = pinned;
        this.regroup();
        await this.emit({ name: 'writePinnedPreferences', localIds: pinned });
        if (name === 'unpinSite') await this.emit({ name: 'reloadRows' });
      }
    } else if (name === 'closePicker') { this.state['pickerOpen'] = false; }
    else if (name === 'openSitePicker') {
      const reopening = this.state['pickerOpen'] === false;
      this.state['pickerOpen'] = true;
      if (this.state['mode'] === 'default') this.state['mode'] = 'selection';
      this.regroup();
      const source = this.state['mode'] === 'wpcom_sites_only' ? 'wpcom_sites' : 'all_sites';
      if (reopening) await this.emit({ name: 'readPinnedAndRecentPreferences' });
      await this.emit({ name: 'readSites', source: source });
      if (!reopening) await this.emit({ name: 'readPinnedAndRecentPreferences' });
    } else if (name === 'tapSiteRow' || name === 'selectSite') {
      if (this.state['actionMode'] === 'pin') {
        this.state['result'] = JSON.parse('null') as Object;
        await this.emit({ name: 'renderPinControls', localIds: numbers(this.state['orderedRows']) });
      } else {
        const id = event['localId'] as number;
        if (numbers(this.state['orderedRows']).includes(id)) {
          this.state['visibleLocalIdsBeforeSelection'] = numbers(this.state['orderedRows']).slice();
          this.persistence['persistedRecentLocalIds'] = [id].concat(numbers(this.persistence['persistedRecentLocalIds']).filter((other: number): boolean => other !== id));
          this.state['selectionOutcome'] = JSON.parse(JSON.stringify({ status: 'selected', localId: id })) as Record<string, Object>;
          this.state['pickerOpen'] = false;
          await this.emit({ name: 'writeRecentPreferences', localId: id });
          await this.emit({ name: 'publishSiteSelection', localId: id });
          await this.emit({ name: 'closePicker' });
        }
      }
    } else if (name === 'manualRefreshFailure') { this.state['refreshing'] = false; }
    else if (name === 'retryManualRefresh' || name === 'manualRefresh') {
      this.state['refreshing'] = true;
      await this.emit({ name: 'fetchSites', count: 1 });
      const outcome = await this.leaf.fetchSites();
      if (outcome !== undefined && outcome['type'] === 'success') {
        this.setSites(outcome['storeSites']); this.regroup();
        await this.emit({ name: 'replaceDisplayedSitesAfterSuccess', count: 1 });
      }
      this.state['refreshFailed'] = outcome['type'] !== 'success';
      this.state['refreshing'] = false;
    } else if (name === 'recreatePicker') {
      this.regroup();
      await this.emit({ name: 'restorePickerState', state: ['search_query', 'pin_mode'] });
      await this.emit({ name: 'reloadFilteredRows' });
    } else if (name === 'longPressSite') {
      const site = this.sites.find((item: Site): boolean => item.localId === event['localId']);
      if (site !== undefined && !site.wpComAccessible && this.state['actionMode'] !== 'pin')
        await this.emit({ name: 'showRemoveSelfHostedDialog', localId: site.localId });
    }
    await this.persist();
  }
}
