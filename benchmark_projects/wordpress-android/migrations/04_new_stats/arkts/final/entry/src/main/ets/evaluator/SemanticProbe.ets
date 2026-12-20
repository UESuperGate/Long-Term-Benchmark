import { common } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';
import { NewStatsEffect, NewStatsInput, NewStatsLeaf } from '../integration/NewStatsPageIntegration';
import { MountedNewStatsPageOwner, NewStatsPageRuntime } from '../pages/NewStatsPageOwner';
export interface PageRecreator { recreate(): Promise<void>; }
export interface SemanticPayload { key: string; episodeJson: string; }
interface RuntimeFixture { given: Record<string, Object>; event: Record<string, Object>; observationFields: string[]; }
interface Snapshot { pageOwnerId: string; controllerOwnerId: string; storeSource: string; featureAvailable: boolean; state: Record<string, Object>; persistence: Record<string, Object>; reopenedState: Record<string, Object>; }
interface RuntimeEvidence { pageOwnerId: string; controllerOwnerId: string; previousPageOwnerId: string; previousControllerOwnerId: string; storeSource: string; evaluatorStoreWrites: number; detachedControllers: number; leafCalls: NewStatsEffect[]; pageRecreated: boolean; storageReopened: boolean; }
interface Observed { state: Record<string, Object>; effects: NewStatsEffect[]; }
interface Episode { schemaVersion: number; taskId: string; caseKey: string; given: Record<string, Object>; event: Record<string, Object>; givenEstablished: boolean; commonEntryObserved: boolean; entryOwner: string; before: Snapshot; after: Snapshot; observed: Observed; invokedProductionMethods: string[]; transitionExecuted: boolean; earlyExit: boolean; runtimeEvidence: RuntimeEvidence; }
function omit(value: Record<string, Object>, excluded: string[]): Record<string, Object> { const result: Record<string, Object> = {}; for (const key of Object.keys(value)) if (!excluded.includes(key)) result[key] = value[key]; return result; }
function copy(value: Record<string, Object>): Record<string, Object> { return JSON.parse(JSON.stringify(value)) as Record<string, Object>; }
function record(value: Object | undefined): Record<string, Object> { return value === undefined || value === null ? {} : value as Record<string, Object>; }
const FIXTURES: Record<string, RuntimeFixture> = JSON.parse("{\"metric_replot_persist\":{\"given\":{\"siteId\":123,\"period\":\"last_7_days\",\"selectedMetric\":\"views\",\"loadedPeriodData\":{\"totals\":{\"views\":7000,\"visitors\":700,\"likes\":50,\"comments\":25,\"posts\":5},\"points\":[{\"period\":\"2024-01-14\",\"views\":1000,\"visitors\":300},{\"period\":\"2024-01-15\",\"views\":1500,\"visitors\":400}]},\"periodFetchCount\":1},\"event\":{\"name\":\"selectMetric\",\"metric\":\"visitors\"},\"observationFields\":[\"selectedMetric\",\"chartTotal\",\"chartPointValues\",\"persistedMetric\",\"periodFetchCount\"]},\"hourly_fallback_restore\":{\"given\":{\"siteId\":123,\"period\":\"today\",\"persistedMetric\":\"visitors\",\"displayedMetric\":\"views\",\"chartState\":\"loaded\",\"hourlySeriesMetrics\":[\"views\"],\"metricPickedOnCurrentPeriod\":false},\"event\":{\"name\":\"selectPeriod\",\"period\":\"last_7_days\"},\"observationFields\":[\"period\",\"selectedMetric\",\"chartState\",\"persistedMetric\"]},\"explicit_hourly_unavailable\":{\"given\":{\"siteId\":123,\"period\":\"today\",\"selectedMetric\":\"views\",\"chartState\":\"loaded\",\"bottomStats\":{\"state\":\"loaded\",\"metrics\":[\"views\",\"visitors\",\"likes\",\"comments\",\"posts\"]},\"periodFetchCount\":1},\"event\":{\"name\":\"selectMetric\",\"metric\":\"visitors\"},\"observationFields\":[\"selectedMetric\",\"chartState\",\"bottomStats\",\"persistedMetric\",\"periodFetchCount\"]},\"bar_soft_select\":{\"given\":{\"committedPeriod\":\"last_7_days\",\"selectedMetric\":\"views\",\"selectedBar\":null,\"chartType\":\"bar\",\"periodFetchCount\":1,\"currentPoints\":[{\"period\":\"2024-01-14\",\"views\":1000,\"visitors\":300,\"likes\":3,\"comments\":1,\"posts\":1},{\"period\":\"2024-01-15\",\"views\":1500,\"visitors\":400,\"likes\":4,\"comments\":2,\"posts\":1}],\"previousPoints\":[{\"period\":\"2024-01-07\",\"views\":800,\"visitors\":250,\"likes\":2,\"comments\":0,\"posts\":1},{\"period\":\"2024-01-08\",\"views\":1200,\"visitors\":350,\"likes\":3,\"comments\":1,\"posts\":1}]},\"event\":{\"name\":\"tapChartBucket\",\"index\":0},\"observationFields\":[\"committedPeriod\",\"effectivePeriod\",\"selectedBar\",\"chartHeader\",\"bottomValues\",\"periodFetchCount\",\"surfaces\"]},\"bar_drill_commit\":{\"given\":{\"committedPeriod\":\"last_7_days\",\"effectivePeriod\":{\"type\":\"custom\",\"start\":\"2024-01-14\",\"end\":\"2024-01-14\"},\"selectedBar\":{\"index\":0,\"rawPeriod\":\"2024-01-14\",\"canDrillDown\":true},\"givenEstablishedBy\":[{\"name\":\"loadPeriodData\"},{\"name\":\"tapChartBucket\",\"index\":0}]},\"event\":{\"name\":\"drillIntoSelectedBucket\"},\"observationFields\":[\"committedPeriod\",\"effectivePeriod\",\"selectedBar\",\"isLoadingNewPeriodAfterCompletion\"]},\"future_bucket_noop\":{\"given\":{\"period\":\"this_week\",\"chartType\":\"bar\",\"selectedBar\":null,\"periodFetchCount\":1,\"points\":[{\"period\":\"2024-01-14\",\"views\":1000,\"isUpcoming\":false},{\"period\":\"2024-01-15\",\"views\":1500,\"isUpcoming\":false},{\"period\":\"2024-01-16\",\"views\":0,\"isUpcoming\":true}],\"wholePeriodAverage\":3500},\"event\":{\"name\":\"tapChartBucket\",\"index\":2},\"observationFields\":[\"selectedBar\",\"effectivePeriod\",\"committedPeriod\",\"periodFetchCount\",\"wholePeriodAverage\"]},\"period_origin_restore\":{\"given\":{\"siteId\":123,\"clockDate\":\"2026-10-30\",\"persistedPeriod\":{\"type\":\"custom\",\"start\":\"2026-09-01\",\"end\":\"2026-09-30\"},\"persistedOrigin\":\"last_30_days\",\"processState\":\"recreated\",\"givenEstablishedBy\":[{\"name\":\"selectPeriod\",\"period\":\"last_30_days\"},{\"name\":\"navigateBackward\"},{\"name\":\"recreateStatsSurface\"}]},\"event\":{\"name\":\"navigateForwardAfterRestore\"},\"observationFields\":[\"restoredPeriod\",\"restoredOrigin\",\"selectedPeriodAfterNavigation\",\"canNavigateForwardAfterNavigation\"]},\"cached_revalidation_recovery\":{\"given\":{\"siteId\":123,\"today\":\"2026-10-23\",\"period\":\"last_7_days\",\"requestIdentity\":{\"surface\":\"views_chart\",\"siteId\":123,\"today\":\"2026-10-23\",\"period\":\"last_7_days\",\"variant\":null},\"displayedCachedResult\":{\"views\":7000},\"loadingPlaceholderVisible\":false,\"needsRevalidation\":true,\"nextRevalidationOutcome\":{\"views\":7100},\"givenEstablishedBy\":[{\"name\":\"revisitStatsSurface\"},{\"name\":\"backgroundRevalidation\",\"outcome\":\"network_error\",\"observableResult\":\"cached_content_preserved\"}]},\"event\":{\"name\":\"retryBackgroundRevalidation\"},\"observationFields\":[\"chartState\",\"views\",\"loadingPlaceholderVisible\",\"needsRevalidation\"]},\"pull_refresh_inflight_isolation\":{\"given\":{\"siteId\":123,\"period\":\"last_7_days\",\"displayedCachedResult\":{\"views\":7000},\"olderRequest\":{\"status\":\"in_flight\",\"resultWhenReleased\":{\"views\":7050}},\"refreshRequestResult\":{\"views\":7200},\"completionOrder\":[\"refresh_request\",\"older_request\"]},\"event\":{\"name\":\"pullToRefresh\"},\"observationFields\":[\"refreshingAfterCompletion\",\"visibleViews\",\"cachedViewsForNextVisit\"]},\"plan_gate_presentation\":{\"given\":{\"siteId\":123,\"period\":\"last_7_days\",\"userCanViewStats\":true,\"selectedLocationType\":\"countries\",\"countriesState\":{\"type\":\"loaded\",\"items\":[\"US\"]},\"regionResponse\":{\"httpStatus\":403,\"body\":\"{\\\"error\\\":\\\"unauthorized\\\",\\\"message\\\":\\\"localized\\\"}\"},\"planActionDestination\":\"site_upgrade_plans\"},\"event\":{\"name\":\"selectLocationType\",\"locationType\":\"regions\"},\"observationFields\":[\"selectedLocationType\",\"regions\",\"countriesStatePreserved\"]},\"metric_reselect_same_noop\":{\"given\":{\"siteId\":123,\"period\":\"today\",\"persistedMetric\":\"visitors\",\"displayedMetric\":\"views\",\"chartState\":\"loaded\",\"metricPickedOnCurrentPeriod\":false},\"event\":{\"name\":\"selectMetric\",\"metric\":\"views\"},\"observationFields\":[\"period\",\"displayedMetric\",\"chartState\",\"persistedMetric\",\"periodFetchCount\"]},\"bar_tap_toggle_clear\":{\"given\":{\"committedPeriod\":\"last_7_days\",\"selectedMetric\":\"views\",\"selectedBar\":{\"index\":0,\"canDrillDown\":true},\"periodFetchCount\":1},\"event\":{\"name\":\"tapChartBucket\",\"index\":0},\"observationFields\":[\"committedPeriod\",\"effectivePeriod\",\"selectedBar\",\"chartHeader\",\"bottomValues\",\"periodFetchCount\"]},\"foreground_error_retry_recovery\":{\"given\":{\"siteId\":123,\"period\":\"last_7_days\",\"initialChartState\":\"error\",\"initialBottomStatsState\":\"hidden\",\"nextFetchOutcome\":{\"views\":2500}},\"event\":{\"name\":\"retryLoad\"},\"observationFields\":[\"chartState\",\"bottomStatsState\",\"views\",\"previousViews\",\"periodFetchCount\"]}}") as Record<string, RuntimeFixture>;
class RecordingLeaf implements NewStatsLeaf {
  effects: NewStatsEffect[] = [];
  private given: Record<string, Object>;
  private olderResolve?: (result: Record<string, Object>) => void;
  constructor(given: Record<string, Object>) { this.given = given; }
  async emit(effect: NewStatsEffect): Promise<void> { this.effects.push(JSON.parse(JSON.stringify(effect)) as NewStatsEffect); }
  clear(): void { this.effects = []; }
  cachedData(): Record<string, Object> {
    if (this.given['loadedPeriodData'] !== undefined) return copy(record(this.given['loadedPeriodData']));
    const current = JSON.parse("[{\"period\": \"2024-01-14\", \"views\": 1000, \"visitors\": 300, \"likes\": 3, \"comments\": 1, \"posts\": 1}, {\"period\": \"2024-01-15\", \"views\": 1500, \"visitors\": 400, \"likes\": 4, \"comments\": 2, \"posts\": 1}]") as Record<string, Object>[];
    const previous = JSON.parse("[{\"period\": \"2024-01-07\", \"views\": 800, \"visitors\": 250, \"likes\": 2, \"comments\": 0, \"posts\": 1}, {\"period\": \"2024-01-08\", \"views\": 1200, \"visitors\": 350, \"likes\": 3, \"comments\": 1, \"posts\": 1}]") as Record<string, Object>[];
    const result: Record<string, Object> = {};
    result['points'] = this.given['currentPoints'] ?? this.given['points'] ?? current;
    result['previousPoints'] = this.given['previousPoints'] ?? previous;
    return result;
  }
  async fetch(kind: string, _request: Record<string, Object>): Promise<Record<string, Object>> {
    if (kind === 'backgroundFailure') throw new Error('controlled_network_error');
    if (kind === 'revalidate') return copy(record(this.given['nextRevalidationOutcome']));
    if (kind === 'regions') return copy(record(this.given['regionResponse']));
    if (kind === 'older') return new Promise<Record<string, Object>>((resolve) => { this.olderResolve = resolve; });
    if (kind === 'refresh') {
      const result = copy(record(this.given['refreshRequestResult']));
      const older = record(this.given['olderRequest']);
      setTimeout(() => { if (this.olderResolve !== undefined) this.olderResolve(record(older['resultWhenReleased'])); }, 50);
      return result;
    }
    if (kind === 'retry') {
      const result = copy(record(this.given['nextFetchOutcome']));
      const previous = this.cachedData()['previousPoints'] as Record<string, Object>[];
      result['previousViews'] = previous.reduce((sum: number, row: Record<string, Object>) => sum + (row['views'] as number), 0);
      return result;
    }
    return this.cachedData();
  }
}
let fixture: RuntimeFixture;
let leaf: RecordingLeaf;
let context: common.UIAbilityContext;
let sequence: number = 0;
export function prepareSemanticCase(value: common.UIAbilityContext, key: string): void {
  context = value; fixture = FIXTURES[key]; leaf = new RecordingLeaf(fixture.given); sequence = 0;
  let state = copy(fixture.given);
  state = omit(state, ['givenEstablishedBy', 'nextRevalidationOutcome', 'refreshRequestResult', 'olderRequest', 'completionOrder', 'regionResponse', 'nextFetchOutcome']);
  const steps = fixture.given['givenEstablishedBy'] as Record<string, Object>[] | undefined;
  if (steps !== undefined && steps.some((step: Record<string, Object>) => step['name'] === 'loadPeriodData')) {
    state['selectedBar'] = JSON.parse('null') as Object; state = omit(state, ['effectivePeriod']);
  }
  if (steps !== undefined && steps.some((step: Record<string, Object>) => step['name'] === 'navigateBackward')) {
    state = omit(state, ['persistedPeriod', 'persistedOrigin']);
  }
  const input: NewStatsInput = { state: state, persistence: {}, leaf: leaf };
  NewStatsPageRuntime.configure(context, input);
}
async function snapshot(owner: MountedNewStatsPageOwner): Promise<Snapshot> {
  const prefs = await preferences.getPreferences(context, 'wordpress_new_stats');
  return { pageOwnerId: owner.ownerId(), controllerOwnerId: owner.controllerId(), storeSource: owner.storeSource(), featureAvailable: owner.featureAvailable(),
    state: owner.currentState(), persistence: owner.currentPersistence(), reopenedState: JSON.parse(await prefs.get('state', '{}') as string) as Record<string, Object> };
}
async function input(owner: MountedNewStatsPageOwner, name: string, control: string): Promise<void> {
  const revision = owner.revision;
  console.info('LTB_UI_REQUEST:' + JSON.stringify({ sequence: ++sequence, name: name, control: control, kind: 'click', text: '' }));
  for (let attempt = 0; owner.revision === revision && attempt < 400; attempt++) await new Promise<void>((resolve) => setTimeout(resolve, 25));
  if (owner.revision === revision) throw new Error(`Visible callback not observed: ${name}`);
}
async function dispatch(owner: MountedNewStatsPageOwner, step: Record<string, Object>): Promise<void> {
  const name = step['name'] as string;
  if (name === 'selectMetric') await input(owner, name, 'metric-' + (step['metric'] as string));
  else if (name === 'selectPeriod') await input(owner, name, 'period-' + (step['period'] as string));
  else if (name === 'tapChartBucket') await input(owner, name, 'bucket-' + (step['index'] as number).toString());
  else if (name === 'selectLocationType') await input(owner, name, 'location-' + (step['locationType'] as string));
  else if (['drillIntoSelectedBucket', 'navigateBackward', 'navigateForwardAfterRestore', 'retryBackgroundRevalidation', 'pullToRefresh', 'retryLoad', 'openStats'].includes(name)) await input(owner, name, name);
  else await owner.invoke(name === 'backgroundRevalidation' ? 'backgroundRevalidationFailure' : name, step);
}
export async function runSemanticCase(key: string, recreator: PageRecreator): Promise<SemanticPayload> {
  let owner = await NewStatsPageRuntime.waitForOwnerAfter();
  const original = owner; let recreated = false;
  const methods: string[] = [];
  if (owner.featureAvailable()) {
    const steps = fixture.given['givenEstablishedBy'] as Record<string, Object>[] | undefined;
    if (steps !== undefined) for (const step of steps) {
      await dispatch(owner, step);
      if (step['name'] === 'recreateStatsSurface') {
        methods.push(...owner.invocationTrace); await recreator.recreate();
        owner = await NewStatsPageRuntime.waitForOwnerAfter(owner.ownerId()); recreated = true;
      }
    }
  } else await input(owner, 'openStats', 'openStats');
  leaf.clear(); const before = await snapshot(owner);
  if (owner.featureAvailable()) await dispatch(owner, fixture.event);
  const after = await snapshot(owner); methods.push(...owner.invocationTrace);
  const state: Record<string, Object> = {};
  if (owner.featureAvailable()) for (const field of fixture.observationFields) state[field] = after.state[field];
  else state['surface'] = 'legacy_stats';
  const episode: Episode = {
    schemaVersion: 2, taskId: '04_new_stats', caseKey: key, given: fixture.given, event: fixture.event,
    givenEstablished: true, commonEntryObserved: true, entryOwner: 'pages/Index', before: before, after: after,
    observed: { state: state, effects: leaf.effects }, invokedProductionMethods: methods,
    transitionExecuted: owner.featureAvailable(), earlyExit: !owner.featureAvailable(),
    runtimeEvidence: { pageOwnerId: after.pageOwnerId, controllerOwnerId: after.controllerOwnerId,
      previousPageOwnerId: original.ownerId(), previousControllerOwnerId: original.controllerId(),
      storeSource: after.storeSource, evaluatorStoreWrites: 0, detachedControllers: 0, leafCalls: leaf.effects,
      pageRecreated: recreated, storageReopened: JSON.stringify(after.state) === JSON.stringify(after.reopenedState) }
  };
  return { key: key, episodeJson: JSON.stringify(episode) };
}
