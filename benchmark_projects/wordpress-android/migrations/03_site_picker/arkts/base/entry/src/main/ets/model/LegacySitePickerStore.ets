import { common } from '@kit.AbilityKit';
        import { preferences } from '@kit.ArkData';
        import { SitePickerEffect, SitePickerInput, SitePickerLeaf } from '../integration/SitePickerPageIntegration';

        function clone(value: Record<string, Object>): Record<string, Object> {
          return JSON.parse(JSON.stringify(value)) as Record<string, Object>;
        }

        function parsed(value: string): Record<string, Object> {
          return JSON.parse(value) as Record<string, Object>;
        }

        export class LegacySitePickerStore {
          private state: Record<string, Object> = {};
          private persistence: Record<string, Object> = {};
          private leaf: SitePickerLeaf;
          private prefs: preferences.Preferences;

          private constructor(store: preferences.Preferences, input: SitePickerInput) {
            this.prefs = store;
            this.leaf = input.leaf;
          }

          static async create(context: common.UIAbilityContext, input: SitePickerInput,
            initialize: boolean): Promise<LegacySitePickerStore> {
            const prefs = await preferences.getPreferences(context, 'wordpress_site_picker');
            if (initialize) {
              await prefs.clear();
              await prefs.put('state', JSON.stringify(input.state));
              await prefs.put('persistence', JSON.stringify(input.persistence));
              await prefs.flush();
            }
            const store = new LegacySitePickerStore(prefs, input);
            store.state = parsed(await prefs.get('state', '{}') as string);
            store.persistence = parsed(await prefs.get('persistence', '{}') as string);
            return store;
          }

          currentState(): Record<string, Object> { return clone(this.state); }
          currentPersistence(): Record<string, Object> { return clone(this.persistence); }

          async invoke(name: string, event: Record<string, Object>): Promise<void> {
            await this.dispatch(name, event);
            await this.persist();
          }

          private async emit(effect: SitePickerEffect): Promise<void> { await this.leaf.emit(effect); }

          private replaceState(value: string): void { this.state = parsed(value); }

          private async persist(): Promise<void> {
            await this.prefs.put('state', JSON.stringify(this.state));
            await this.prefs.put('persistence', JSON.stringify(this.persistence));
            await this.prefs.flush();
          }

          private async dispatch(name: string, event: Record<string, Object>): Promise<void> {
            if (name === 'openSitePicker' || name === 'clearSearch' || name === 'recreatePicker') {
              const raw = this.state['storeSites'] ?? this.state['rows'] ?? this.state['orderedRows'];
              const sites = Array.isArray(raw) ? raw as Object[] : [];
              const ids = sites.map((value: Object): number => typeof value === 'number' ? value : (value as Record<string, Object>)['localId'] as number);
              this.state['orderedRows'] = ids;
              this.state['visibleLocalIds'] = ids;
              this.state['sections'] = JSON.parse(JSON.stringify([{ name: 'all', localIds: ids }])) as Object;
              this.state['mode'] = 'legacy_selection';
              this.state['pickerOpen'] = true;
              this.state['pinControlsVisible'] = false;
              this.state['rowSelectionEnabled'] = true;
              if (name === 'clearSearch') this.state['searchQuery'] = '';
              await this.emit({ name: 'readSites', source: 'all_sites' });
            } else if (name === 'enterSearchQuery') {
              this.state['activeSearchQuery'] = event['query'];
            } else if (name === 'enterPinMode' || name === 'togglePin' || name === 'unpinSite' || name === 'longPressSite') {
              this.state['actionMode'] = 'legacy_visibility';
              await this.emit({ name: 'openLegacyVisibilityEditor' });
            } else if (name === 'closePicker') this.state['pickerOpen'] = false;
            else if (name === 'selectSite' || name === 'tapSiteRow') {
              this.state['pickerOpen'] = false;
              await this.emit({ name: 'publishSiteSelection', localId: event['localId'] as number });
            } else if (name === 'manualRefresh' || name === 'retryManualRefresh') {
              await this.emit({ name: 'fetchSites', count: 1 });
              const outcome = await this.leaf.fetchSites();
              this.state['refreshing'] = false;
              this.state['refreshFailed'] = outcome['type'] !== 'success';
              if (outcome['type'] === 'success') this.state['storeSites'] = outcome['storeSites'];
            }
          }
        }
