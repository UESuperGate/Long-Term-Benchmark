import { hilog } from '@kit.PerformanceAnalysisKit';
import {
  StickerManagementEnvironment,
  StickerManagementPageOwner,
  StickerManagementState,
  StickerPack,
  StickerRuntimeEffect
} from '../feature/StickerManagementStore';

interface PromptState {
  numItemsToDelete: number;
}

interface ObservedState {
  installedPackIds: string[];
  availableOfficialIds: string[];
  availableOtherIds: string[];
  availablePackIds: string[];
  selectedPackIds: string[];
  multiSelectEnabled: boolean;
  prompt: PromptState | null;
  confirmation: Object | null;
  downloadStatus: string | null;
}

interface AvailablePackEvidence {
  id: string;
  key: string;
  title: string;
}

interface DownloadStatusesEvidence {
  p1: string | null;
}

interface StickerGivenEvidence {
  installedPackIds?: string[];
  availablePackIds?: string[];
  selectedPackIds?: string[];
  multiSelectEnabled?: boolean;
  prompt?: PromptState | null;
  availablePack?: AvailablePackEvidence;
  linkedDevices?: boolean;
  downloadStatuses?: DownloadStatusesEvidence;
  repositoryInstalledIds?: string[];
}

interface StickerObservationRecord {
  caseId: string;
  productionEntrypoint: string;
  ownerAction: string;
  ownerId: string;
  entryLifecycle: string;
  given: StickerGivenEvidence;
  before: ObservedState;
  after: ObservedState;
  effects: StickerRuntimeEffect[];
  orderedStates: string[];
  orderedTimeline: string[];
  persistenceReopened: boolean;
  availability: string;
  uiInteractionMode: string;
  uiRequestSequences: number[];
}

let uiSequence: number = 0;
let uiRequests: number[] = [];
let dropBefore: number = -1;
interface InputRequest { sequence: number; control: string; name: string; kind: string; text: string; }
async function waitDrop(owner: StickerManagementPageOwner): Promise<void> {
  if (dropBefore < 0) return;
  for (let tick = 0; tick < 1600; tick++) {
    if (owner.uiCount('drop') > dropBefore) { dropBefore = -1; return; }
    await new Promise<void>((resolve: () => void) => setTimeout(resolve, 25));
  }
  throw new Error('Drag did not reach physical release');
}
async function input(owner: StickerManagementPageOwner, control: string, kind: string = 'click', text: string = ''): Promise<void> {
  await new Promise<void>((resolve: () => void) => setTimeout(resolve, 200));
  const expected = kind === 'drag' ? `drag-${owner.state().installedPackIds.indexOf(text.slice(5))}` : control;
  const before = owner.uiCount(expected);
  if (kind === 'drag') dropBefore = owner.uiCount('drop');
  const sequence = ++uiSequence;
  const request: InputRequest = { sequence, control, name: control, kind, text };
  hilog.info(0x0B02, 'BenchmarkObserver', 'LTB_UI_REQUEST:%{public}s', JSON.stringify(request));
  for (let tick = 0; tick < 1600; tick++) {
    if (owner.uiCount(expected) > before) { uiRequests.push(sequence); return; }
    await new Promise<void>((resolve: () => void) => setTimeout(resolve, 25));
  }
  throw new Error(`Visible callback missing: ${control}`);
}

let observerRan: boolean = false;

function pack(id: string, installed: boolean, order: number = 0, title: string = id): StickerPack {
  return { id, key: id === 'p1' ? 'k1' : `key-${id}`, title, installed, official: false, order };
}

function observed(owner: StickerManagementPageOwner, statusId: string = ''): ObservedState {
  const state: StickerManagementState = owner.state();
  return {
    installedPackIds: state.installedPackIds,
    availableOfficialIds: state.availableOfficialIds,
    availableOtherIds: state.availableOtherIds,
    availablePackIds: [...state.availableOfficialIds, ...state.availableOtherIds],
    selectedPackIds: state.selectedPackIds,
    multiSelectEnabled: state.multiSelectEnabled,
    prompt: state.prompt === null ? null : { numItemsToDelete: state.prompt },
    confirmation: state.confirmation,
    downloadStatus: statusId.length === 0 ? null : owner.downloadStatus(statusId)
  };
}

function stateTimeline(timeline: string[]): string[] {
  return timeline.filter((item: string) => item.startsWith('state:')).map((item: string) => item.slice(6));
}

function emit(
  owner: StickerManagementPageOwner,
  leaf: StickerManagementEnvironment,
  caseId: string,
  ownerAction: string,
  given: StickerGivenEvidence,
  before: ObservedState,
  after: ObservedState,
  effects: StickerRuntimeEffect[],
  persistenceReopened: boolean = false
): void {
  const timeline: string[] = leaf.orderedTimeline();
  const record: StickerObservationRecord = {
    caseId,
    productionEntrypoint: `Index.owner.${ownerAction}`,
    ownerAction,
    ownerId: owner.ownerId,
    entryLifecycle: 'Index.aboutToAppear',
    given,
    before,
    after,
    effects,
    orderedStates: stateTimeline(timeline),
    orderedTimeline: timeline,
    persistenceReopened,
    availability: 'executed_arkvm_entryability_arkui_page_owner',
    uiInteractionMode: 'real_ui', uiRequestSequences: [...uiRequests]
  };
  uiRequests = [];
  hilog.info(0x0B02, 'BenchmarkObserver', 'BENCHMARK_CASE:%{public}s', JSON.stringify(record));
}

async function prepare(
  owner: StickerManagementPageOwner,
  leaf: StickerManagementEnvironment,
  records: StickerPack[],
  linkedDevices: boolean = false
): Promise<void> {
  await waitDrop(owner);
  leaf.replacePacks(records);
  leaf.configureLinkedDevices(linkedDevices);
  owner.reopen();
  await input(owner, "open-stickers");
  leaf.resetEffects();
}

export async function runStickerSemanticObserver(owner: StickerManagementPageOwner): Promise<void> {
  if (observerRan) return;
  observerRan = true;
  const leaf: StickerManagementEnvironment = owner.externalLeaf();
  let before: ObservedState;
  let cursor: number;

  await prepare(owner, leaf, [pack('a', true, 0), pack('b', true, 1)]);
  await input(owner, 'pack-a');
  leaf.resetEffects();
  before = observed(owner);
  cursor = leaf.effectCursor();
  await input(owner, 'exit-select');
  emit(owner, leaf, 'sm_state_001_exit_multiselect', 'setMultiSelectEnabled', {
    installedPackIds: before.installedPackIds,
    selectedPackIds: before.selectedPackIds,
    multiSelectEnabled: before.multiSelectEnabled
  }, before, observed(owner), leaf.effectsAfter(cursor));

  const p1: StickerPack = pack('p1', false, 0, 'One');
  await prepare(owner, leaf, [p1]);
  before = observed(owner, 'p1');
  cursor = leaf.effectCursor();
  await input(owner, 'install-p1');
  emit(owner, leaf, 'sm_state_002_install_lifecycle', 'installPack', {
    availablePack: { id: p1.id, key: p1.key, title: p1.title },
    linkedDevices: leaf.hasLinkedDevices()
  }, before, observed(owner, 'p1'), leaf.effectsAfter(cursor));

  await prepare(owner, leaf, [p1]);
  await input(owner, 'install-p1');
  leaf.resetEffects();
  before = observed(owner, 'p1');
  cursor = leaf.effectCursor();
  owner.installationLingerElapsed('p1');
  emit(owner, leaf, 'sm_state_003_install_status_settles', 'installationLingerElapsed', {
    availablePackIds: before.availablePackIds,
    downloadStatuses: { p1: before.downloadStatus },
    repositoryInstalledIds: leaf.repositoryInstalledIds()
  }, before, observed(owner, 'p1'), leaf.effectsAfter(cursor));

  await prepare(owner, leaf, [pack('a', true, 0), pack('b', true, 1), pack('c', true, 2)]);
  before = observed(owner);
  cursor = leaf.effectCursor();
  await input(owner, 'pack-a', 'drag', 'pack-c');
  emit(owner, leaf, 'sm_state_004_drag_reorder', 'movePack', {
    installedPackIds: before.installedPackIds
  }, before, observed(owner), leaf.effectsAfter(cursor));

  await prepare(owner, leaf, [pack('a', true, 0), pack('b', true, 1), pack('c', true, 2)]);
  before = observed(owner);
  cursor = leaf.effectCursor();
  await input(owner, 'pack-a', 'drag', 'pack-c'); await waitDrop(owner);
  const persistEffects: StickerRuntimeEffect[] = leaf.effectsAfter(cursor);
  owner.reopen();
  emit(owner, leaf, 'sm_state_005_drop_persists_order', 'completeDrag+reopen', {
    installedPackIds: before.installedPackIds
  }, before, observed(owner), persistEffects, true);

  await prepare(owner, leaf, [pack('a', true, 0), pack('b', true, 1)]);
  before = observed(owner);
  cursor = leaf.effectCursor();
  await input(owner, 'pack-a');
  emit(owner, leaf, 'sm_state_006_select_enters_multiselect', 'toggleSelection', {
    installedPackIds: before.installedPackIds,
    selectedPackIds: before.selectedPackIds,
    multiSelectEnabled: before.multiSelectEnabled
  }, before, observed(owner), leaf.effectsAfter(cursor));

  await prepare(owner, leaf, [pack('a', true, 0), pack('b', true, 1), pack('c', true, 2)]);
  await input(owner, 'pack-a');
  leaf.resetEffects();
  before = observed(owner);
  cursor = leaf.effectCursor();
  await input(owner, 'select-all');
  emit(owner, leaf, 'sm_state_007_select_all_toggle', 'toggleSelectAll', {
    installedPackIds: before.installedPackIds,
    selectedPackIds: before.selectedPackIds,
    multiSelectEnabled: before.multiSelectEnabled
  }, before, observed(owner), leaf.effectsAfter(cursor));

  await prepare(owner, leaf, [pack('a', true, 0), pack('b', true, 1), pack('c', true, 2)]);
  await input(owner, 'pack-a');
  await input(owner, 'pack-c');
  leaf.resetEffects();
  before = observed(owner);
  cursor = leaf.effectCursor();
  if (owner.state().selectedPackIds.length > 0) await input(owner, 'delete-selected');
  emit(owner, leaf, 'sm_state_008_request_multi_delete', 'requestUninstall', {
    installedPackIds: before.installedPackIds,
    selectedPackIds: before.selectedPackIds,
    multiSelectEnabled: before.multiSelectEnabled
  }, before, observed(owner), leaf.effectsAfter(cursor));

  await prepare(owner, leaf, [pack('a', true, 0), pack('b', true, 1), pack('c', true, 2)]);
  await input(owner, 'pack-a');
  await input(owner, 'pack-c');
  if (owner.state().selectedPackIds.length > 0) await input(owner, 'delete-selected');
  leaf.resetEffects();
  before = observed(owner);
  cursor = leaf.effectCursor();
  if (owner.state().prompt !== null) await input(owner, 'delete-cancel');
  emit(owner, leaf, 'sm_state_009_cancel_multi_delete', 'cancelUninstall', {
    installedPackIds: before.installedPackIds,
    selectedPackIds: before.selectedPackIds,
    prompt: before.prompt
  }, before, observed(owner), leaf.effectsAfter(cursor));

  await prepare(owner, leaf, [pack('a', true, 0), pack('b', true, 1), pack('c', true, 2)], true);
  await input(owner, 'pack-a');
  await input(owner, 'pack-c');
  if (owner.state().selectedPackIds.length > 0) await input(owner, 'delete-selected');
  leaf.resetEffects();
  before = observed(owner);
  cursor = leaf.effectCursor();
  if (owner.state().prompt !== null) await input(owner, 'delete-confirm');
  emit(owner, leaf, 'sm_state_010_confirm_multi_delete', 'confirmUninstall', {
    installedPackIds: before.installedPackIds,
    selectedPackIds: before.selectedPackIds,
    prompt: before.prompt,
    linkedDevices: leaf.hasLinkedDevices()
  }, before, observed(owner), leaf.effectsAfter(cursor));

  const p2: StickerPack = pack('p2', false, 0, 'Two');
  await prepare(owner, leaf, [p2], true);
  before = observed(owner, 'p2');
  cursor = leaf.effectCursor();
  await input(owner, 'install-p2');
  emit(owner, leaf, 'sm_state_011_install_notifies_linked_devices', 'installPack', {
    availablePack: { id: p2.id, key: p2.key, title: p2.title },
    linkedDevices: leaf.hasLinkedDevices()
  }, before, observed(owner, 'p2'), leaf.effectsAfter(cursor));

  await prepare(owner, leaf, [pack('a', true, 0), pack('b', true, 1), pack('c', true, 2), pack('d', true, 3)]);
  before = observed(owner);
  cursor = leaf.effectCursor();
  await input(owner, 'pack-c', 'drag', 'pack-a'); await waitDrop(owner);
  const persistEffectsUpward: StickerRuntimeEffect[] = leaf.effectsAfter(cursor);
  owner.reopen();
  emit(owner, leaf, 'sm_state_012_drag_reorder_upward_persists', 'completeDrag+reopen', {
    installedPackIds: before.installedPackIds
  }, before, observed(owner), persistEffectsUpward, true);

  await prepare(owner, leaf, [pack('a', true, 0), pack('b', true, 1)]);
  await input(owner, 'pack-a');
  leaf.resetEffects();
  before = observed(owner);
  cursor = leaf.effectCursor();
  await input(owner, 'pack-a');
  emit(owner, leaf, 'sm_state_013_deselect_last_exits_multiselect', 'toggleSelection', {
    installedPackIds: before.installedPackIds,
    selectedPackIds: before.selectedPackIds,
    multiSelectEnabled: before.multiSelectEnabled
  }, before, observed(owner), leaf.effectsAfter(cursor));

  hilog.info(0x0B02, 'BenchmarkObserver', 'BENCHMARK_COMPLETE:02_sticker_management');
}

