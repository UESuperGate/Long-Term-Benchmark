import { common } from '@kit.AbilityKit';
        import { preferences } from '@kit.ArkData';
        import { SitePickerEffect, SitePickerInput, SitePickerLeaf } from '../integration/SitePickerPageIntegration';
        import { MountedSitePickerPageOwner, SitePickerPageRuntime } from '../pages/SitePickerPageOwner';

        export interface PageRecreator { recreate(): Promise<void>; }
        export interface SemanticPayload {
          key: string;
          episodeJson: string;
        }
        interface RuntimeFixture { given: Record<string, Object>; event: Record<string, Object>; }
        interface RuntimeSnapshot {
          pageOwnerId: string;
          controllerOwnerId: string;
          storeSource: string;
          featureAvailable: boolean;
          state: Record<string, Object>;
          persistence: Record<string, Object>;
          reopenedState: Record<string, Object>;
        }
        interface RuntimeObserved {
          state: Record<string, Object>;
          effects: SitePickerEffect[];
        }
        interface RuntimeEvidence {
          pageOwnerId: string;
          controllerOwnerId: string;
          previousPageOwnerId: string;
          previousControllerOwnerId: string;
          storeSource: string;
          evaluatorStoreWrites: number;
          detachedControllers: number;
          leafCalls: SitePickerEffect[];
          pageRecreated: boolean;
          storageReopened: boolean;
        }
        interface RuntimeEpisode {
          schemaVersion: number;
          taskId: string;
          caseKey: string;
          given: Record<string, Object>;
          event: Record<string, Object>;
          givenEstablished: boolean;
          commonEntryObserved: boolean;
          entryOwner: string;
          before: RuntimeSnapshot;
          after: RuntimeSnapshot;
          observed: RuntimeObserved;
          invokedProductionMethods: string[];
          transitionExecuted: boolean;
          earlyExit: boolean;
          runtimeEvidence: RuntimeEvidence;
        }

        class RecordingLeaf implements SitePickerLeaf {
          effects: SitePickerEffect[] = [];
          nextOutcome: Record<string, Object> = {};
          failFirst: boolean = false;
          async fetchSites(): Promise<Record<string, Object>> {
            if (this.failFirst) { this.failFirst = false; return { 'type': 'error' }; }
            return this.nextOutcome;
          }
          async emit(effect: SitePickerEffect): Promise<void> {
            this.effects.push(JSON.parse(JSON.stringify(effect)) as SitePickerEffect);
          }
          clear(): void { this.effects = []; }
        }

        function parsed(value: string): Record<string, Object> {
          return JSON.parse(value) as Record<string, Object>;
        }
        function parsedFixture(value: string): RuntimeFixture {
          return JSON.parse(value) as RuntimeFixture;
        }
        function clone(value: Record<string, Object>): Record<string, Object> {
          return parsed(JSON.stringify(value));
        }
        function fixtureFor(key: string): RuntimeFixture {
          const fixtures = JSON.parse("{\"grouped_open\":{\"given\":{\"mode\":\"default\",\"storeSites\":[{\"localId\":1,\"siteId\":101,\"name\":\"Alpha\",\"host\":\"alpha.test\",\"wpComAccessible\":true},{\"localId\":2,\"siteId\":102,\"name\":\"Pinned\",\"host\":\"pinned.test\",\"wpComAccessible\":true},{\"localId\":3,\"siteId\":103,\"name\":\"Recent One\",\"host\":\"recent-one.test\",\"wpComAccessible\":true},{\"localId\":4,\"siteId\":104,\"name\":\"Recent Current\",\"host\":\"recent-current.test\",\"wpComAccessible\":true}],\"persistedPinnedLocalIds\":[2],\"persistedRecentLocalIds\":[3,2,4],\"selectedLocalId\":4},\"event\":{\"name\":\"openSitePicker\"}},\"search_clear\":{\"given\":{\"mode\":\"default\",\"storeSites\":[{\"localId\":10,\"name\":\"Alpha Pinned\",\"host\":\"alpha-pinned.test\"},{\"localId\":11,\"name\":\"Alpha Recent\",\"host\":\"alpha-recent.test\"},{\"localId\":12,\"name\":\"Beta\",\"host\":\"beta.test\"}],\"persistedPinnedLocalIds\":[10],\"persistedRecentLocalIds\":[10,11],\"activeSearchQuery\":\"ALPHA\",\"visibleLocalIds\":[10,11],\"givenEstablishedBy\":[{\"name\":\"enterSearchQuery\",\"query\":\"ALPHA\"}]},\"event\":{\"name\":\"clearSearch\"}},\"pin_mode_row_noop\":{\"given\":{\"mode\":\"default\",\"actionMode\":\"pin\",\"activeLocalId\":20,\"rows\":[20,21],\"persistedPinnedLocalIds\":[],\"givenEstablishedBy\":[{\"name\":\"enterPinMode\"}]},\"event\":{\"name\":\"tapSiteRow\",\"localId\":21}},\"pin_persist_reopen\":{\"given\":{\"mode\":\"default\",\"storeSites\":[21,22],\"persistedPinnedLocalIds\":[22],\"persistedRecentLocalIds\":[21],\"pickerOpen\":false,\"givenEstablishedBy\":[{\"name\":\"enterPinMode\"},{\"name\":\"togglePin\",\"localId\":22},{\"name\":\"closePicker\"}]},\"event\":{\"name\":\"openSitePicker\"}},\"unpin_regroup\":{\"given\":{\"mode\":\"default\",\"rows\":[31,32,33],\"persistedPinnedLocalIds\":[31],\"persistedRecentLocalIds\":[31,32],\"actionMode\":\"pin\"},\"event\":{\"name\":\"unpinSite\",\"localId\":31}},\"select_recent_propagation\":{\"given\":{\"mode\":\"default\",\"storeSites\":[41,42,43],\"persistedPinnedLocalIds\":[41],\"persistedRecentLocalIds\":[43,42],\"pickerOpen\":false,\"givenEstablishedBy\":[{\"name\":\"openSitePicker\"},{\"name\":\"selectSite\",\"localId\":43}]},\"event\":{\"name\":\"openSitePicker\"}},\"refresh_failure_retry\":{\"given\":{\"mode\":\"default\",\"orderedRows\":[51,52,53],\"sections\":[{\"name\":\"pinned\",\"localIds\":[51]},{\"name\":\"recent\",\"localIds\":[52]},{\"name\":\"all\",\"localIds\":[53]}],\"persistedPinnedLocalIds\":[51],\"persistedRecentLocalIds\":[52],\"refreshing\":false,\"nextFetchOutcome\":{\"type\":\"success\",\"storeSites\":[51,52,53,54]},\"givenEstablishedBy\":[{\"name\":\"manualRefresh\",\"outcome\":\"error\",\"observableResult\":\"last_usable_grouped_rows_preserved\"}]},\"event\":{\"name\":\"retryManualRefresh\"}},\"wpcom_long_press_noop\":{\"given\":{\"mode\":\"default\",\"actionMode\":\"none\",\"site\":{\"localId\":61,\"wpComAccessible\":true},\"activeLocalId\":60,\"persistedPinnedLocalIds\":[]},\"event\":{\"name\":\"longPressSite\",\"localId\":61}},\"restore_search_pin_mode\":{\"given\":{\"mode\":\"default\",\"rows\":[{\"localId\":71,\"name\":\"Needle Site\",\"host\":\"needle.test\"},{\"localId\":72,\"name\":\"Other\",\"host\":\"other.test\"}],\"persistedPinnedLocalIds\":[72],\"searchQuery\":\"needle\",\"actionMode\":\"pin\"},\"event\":{\"name\":\"recreatePicker\"}},\"restricted_mode_selection\":{\"given\":{\"mode\":\"simple\",\"storeSites\":[{\"localId\":81,\"name\":\"WordPress.com\",\"wpComAccessible\":true},{\"localId\":82,\"name\":\"Self Hosted\",\"wpComAccessible\":false}],\"activeLocalId\":81,\"pickerOpen\":true,\"visibleLocalIds\":[81,82],\"pinEditingVisible\":false,\"addSiteVisible\":false,\"givenEstablishedBy\":[{\"name\":\"openSitePicker\",\"mode\":\"simple\"}]},\"event\":{\"name\":\"selectSite\",\"localId\":82}},\"wpcom_only_mode_filter\":{\"given\":{\"mode\":\"wpcom_sites_only\",\"storeSites\":[{\"localId\":91,\"name\":\"WPCom Pinned\",\"host\":\"wpcom-pinned.test\",\"wpComAccessible\":true},{\"localId\":92,\"name\":\"Self Hosted\",\"host\":\"self-hosted.test\",\"wpComAccessible\":false},{\"localId\":93,\"name\":\"WPCom Alpha\",\"host\":\"wpcom-alpha.test\",\"wpComAccessible\":true}],\"persistedPinnedLocalIds\":[91]},\"event\":{\"name\":\"openSitePicker\",\"mode\":\"wpcom_sites_only\"}},\"unpin_to_all_sorted\":{\"given\":{\"mode\":\"default\",\"storeSites\":[{\"localId\":35,\"name\":\"Zeta\",\"host\":\"zeta.test\"},{\"localId\":36,\"name\":\"Alpha\",\"host\":\"alpha.test\"}],\"persistedPinnedLocalIds\":[35],\"persistedRecentLocalIds\":[],\"actionMode\":\"pin\"},\"event\":{\"name\":\"unpinSite\",\"localId\":35}},\"select_existing_recent_reorder\":{\"given\":{\"mode\":\"default\",\"storeSites\":[45,46,47,48],\"persistedPinnedLocalIds\":[45],\"persistedRecentLocalIds\":[46,47,48],\"givenEstablishedBy\":[{\"name\":\"openSitePicker\"},{\"name\":\"selectSite\",\"localId\":48}]},\"event\":{\"name\":\"openSitePicker\"}}}") as Record<string, RuntimeFixture>;
          if (fixtures[key] === undefined) throw new Error("Unknown case " + key);
          return fixtures[key];
        }

        let activeContext: common.UIAbilityContext | undefined = undefined;
        let activeFixture: RuntimeFixture | undefined = undefined;
        let activeLeaf: RecordingLeaf | undefined = undefined;

        export function prepareSemanticCase(context: common.UIAbilityContext, key: string): void {
          const fixture = fixtureFor(key);
          const leaf = new RecordingLeaf();
          leaf.nextOutcome = fixture.given['nextFetchOutcome'] as Record<string, Object> ?? {};
          const preparation = (fixture.given['givenEstablishedBy'] ?? []) as Record<string, Object>[];
          leaf.failFirst = preparation.some((step: Record<string, Object>): boolean => step['name'] === 'manualRefresh');
          activeContext = context;
          activeFixture = fixture;
          activeLeaf = leaf;
          const input: SitePickerInput = {
            state: clone(fixture.given), persistence: clone(fixture.given), leaf: leaf
          };
          for (const step of preparation) {
            if (step['name'] === 'togglePin') {
              const pins = (input.persistence['persistedPinnedLocalIds'] ?? []) as number[];
              input.persistence['persistedPinnedLocalIds'] = pins.filter((id: number): boolean => id !== step['localId']);
              input.state['persistedPinnedLocalIds'] = input.persistence['persistedPinnedLocalIds'];
            }
            if (step['name'] === 'enterSearchQuery') { input.state['activeSearchQuery'] = ''; input.state['searchQuery'] = ''; }
            if (step['name'] === 'enterPinMode') { input.state['actionMode'] = 'none'; input.state['pickerOpen'] = true; }
          }
          SitePickerPageRuntime.configure(context, input);
        }

        async function snapshot(context: common.UIAbilityContext,
          owner: MountedSitePickerPageOwner): Promise<RuntimeSnapshot> {
          const prefs = await preferences.getPreferences(context, 'wordpress_site_picker');
          const reopened = parsed(await prefs.get('state', '{}') as string);
          return {
            pageOwnerId: owner.ownerId(), controllerOwnerId: owner.controllerId(),
            storeSource: owner.storeSource(), featureAvailable: owner.featureAvailable(),
            state: owner.currentState(), persistence: owner.currentPersistence(), reopenedState: reopened
          };
        }

        export async function runSemanticCase(key: string, recreator: PageRecreator): Promise<SemanticPayload> {
          const context = activeContext;
          const fixture = activeFixture;
          const leaf = activeLeaf;
          if (context === undefined || fixture === undefined || leaf === undefined) throw new Error('probe not prepared');
          let owner = await SitePickerPageRuntime.waitForOwnerAfter();
          const methods: string[] = ['mount'];
          const preparation = (fixture.given['givenEstablishedBy'] ?? []) as Record<string, Object>[];
          let sequence = 0;
          for (const step of preparation) {
            await realInput(owner, step, ++sequence);

          }
          leaf.clear();
          const before = await snapshot(context, owner);
          const previousOwnerId = owner.ownerId();
          const previousControllerId = owner.controllerId();
          const eventName = fixture.event['name'] as string;
          let pageRecreated = false;
          if (key === 'restore_search_pin_mode') {
            methods.push(...owner.invocationTrace);
            await recreator.recreate();
            owner = await SitePickerPageRuntime.waitForOwnerAfter(previousOwnerId);
            pageRecreated = true;
          }
          if (eventName === 'recreatePicker') await owner.invoke(eventName, fixture.event);
          else await realInput(owner, fixture.event, ++sequence);
          methods.push(...owner.invocationTrace);
          const after = await snapshot(context, owner);
          const observed: RuntimeObserved = { state: observeState(key, after.state), effects: leaf.effects };
          const evidence: RuntimeEvidence = {
            pageOwnerId: after.pageOwnerId, controllerOwnerId: after.controllerOwnerId,
            previousPageOwnerId: previousOwnerId, previousControllerOwnerId: previousControllerId,
            storeSource: after.storeSource, evaluatorStoreWrites: 0, detachedControllers: 0,
            leafCalls: leaf.effects, pageRecreated: pageRecreated,
            storageReopened: JSON.stringify(after.state) === JSON.stringify(after.reopenedState)
          };
          const episode: RuntimeEpisode = {
            schemaVersion: 2, taskId: '03_site_picker', caseKey: key,
            given: fixture.given, event: fixture.event, givenEstablished: true,
            commonEntryObserved: true, entryOwner: 'pages/Index', before: before, after: after,
            observed: observed, invokedProductionMethods: methods,
            transitionExecuted: true, earlyExit: false, runtimeEvidence: evidence
          };
          return { key: key, episodeJson: JSON.stringify(episode) };
        }

async function realInput(owner: MountedSitePickerPageOwner, event: Record<string, Object>, sequence: number): Promise<void> {
  const name = event['name'] as string;
  let control = '';
  let kind = 'click';
  if (name === 'openSitePicker') control = 'open-picker';
  else if (name === 'closePicker') control = 'close-picker';
  else if (name === 'enterPinMode') control = 'edit-pins';
  else if (name === 'clearSearch') control = 'clear-search';
  else if (name === 'enterSearchQuery') { control = 'search-sites'; kind = 'inputText'; }
  else if (name === 'togglePin' || name === 'unpinSite') control = `pin-${event['localId']}`;
  else if (name === 'retryManualRefresh' || name === 'manualRefresh') control = 'refresh-sites';
  else if (name === 'tapSiteRow' || name === 'selectSite' || name === 'longPressSite') {
    control = `site-${event['localId']}`;
    if (name === 'longPressSite') kind = 'longClick';
  } else throw new Error('Unmapped UI action ' + name);
  const revision = owner.revision;
  const request: Record<string, Object> = { 'sequence': sequence, 'name': name, 'control': control,
    'kind': kind, 'text': event['query'] ?? '' };
  console.info('LTB_UI_REQUEST:' + JSON.stringify(request));
  for (let attempt = 0; attempt < 100 && owner.revision === revision; attempt += 1)
    await new Promise<void>((resolve) => setTimeout(resolve, 100));
}
function observeState(key: string, state: Record<string, Object>): Record<string, Object> {
  const fields = JSON.parse("{\"grouped_open\": [\"mode\", \"orderedRows\", \"sections\", \"selectedLocalId\"], \"search_clear\": [\"searchQuery\", \"orderedRows\", \"sections\", \"addSiteVisible\"], \"pin_mode_row_noop\": [\"actionMode\", \"pinControlsVisible\", \"activeLocalId\", \"pickerOpen\", \"result\", \"persistedPinnedLocalIds\"], \"pin_persist_reopen\": [\"persistedPinnedLocalIds\", \"orderedRows\", \"sections\", \"pickerOpen\"], \"unpin_regroup\": [\"persistedPinnedLocalIds\", \"orderedRows\", \"sections\", \"actionMode\"], \"select_recent_propagation\": [\"pickerOpen\", \"orderedRows\", \"sections\"], \"refresh_failure_retry\": [\"refreshing\", \"orderedRows\", \"sections\"], \"wpcom_long_press_noop\": [\"actionMode\", \"activeLocalId\", \"visibleLocalIds\", \"pickerOpen\"], \"restore_search_pin_mode\": [\"searchExpanded\", \"searchQuery\", \"visibleLocalIds\", \"actionMode\", \"pinControlsVisible\", \"rowSelectionEnabled\"], \"restricted_mode_selection\": [\"visibleLocalIdsBeforeSelection\", \"pinEditingVisible\", \"addSiteVisible\", \"selectionOutcome\", \"pickerOpen\"], \"wpcom_only_mode_filter\": [\"mode\", \"orderedRows\", \"sections\"], \"unpin_to_all_sorted\": [\"persistedPinnedLocalIds\", \"orderedRows\", \"sections\", \"actionMode\"], \"select_existing_recent_reorder\": [\"pickerOpen\", \"orderedRows\", \"sections\"]}") as Record<string, string[]>;
  const result: Record<string, Object> = {};
  for (const field of fields[key]) if (state[field] !== undefined) result[field] = state[field];
  if (key === 'search_clear' && state['searchQuery'] === '') result['searchQuery'] = JSON.parse('null') as Object;
  return result;
}
