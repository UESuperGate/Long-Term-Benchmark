import { hilog } from '@kit.PerformanceAnalysisKit';
import {
  GifPageResult,
  GifState,
  KeyboardSticker,
  MediaKeyboardEnvironment,
  MediaKeyboardPageOwner,
  MediaKeyboardState,
  MediaRuntimeEffect
} from '../feature/MediaKeyboardStore';

interface ConfirmationState {
  confirmation: KeyboardSticker | null;
}

interface GifRepositoryInput {
  result: string;
  gifIds?: string[];
  hasMore?: boolean;
}

interface MediaGivenEvidence {
  repositoryTabs?: string[];
  initialTab?: string | null;
  offeredTabs?: string[];
  preferredTab?: string;
  restrictedTo?: string[] | null;
  availableTabs?: string[];
  selectedTab?: string;
  searchActive?: boolean;
  searchQuery?: string;
  gifs?: string[];
  loadFailed?: boolean;
  hasMore?: boolean;
  repositoryFirstPage?: GifRepositoryInput;
  repositoryNextPage?: GifRepositoryInput;
  sticker?: KeyboardSticker;
  confirmation?: KeyboardSticker | null;
}

interface MediaObservationRecord {
  caseId: string;
  productionEntrypoint: string;
  ownerAction: string;
  ownerId: string;
  entryLifecycle: string;
  given: MediaGivenEvidence;
  before: Object;
  after: Object;
  effects: MediaRuntimeEffect[];
  availability: string;
  uiInteractionMode: string;
  uiRequestSequences: number[];
}

let uiSequence: number = 0;
let uiRequests: number[] = [];
interface InputRequest { sequence: number; control: string; name: string; kind: string; text: string; }
async function input(owner: MediaKeyboardPageOwner, control: string, kind: string = 'click', text: string = ''): Promise<void> {
  if (control.startsWith('gif-') || (control.startsWith('sticker-') && control !== 'sticker-cancel' && control !== 'sticker-send')) {
    if (!owner.keyboardState().initialized) await input(owner, 'open-media');
    const tab: string = control.startsWith('gif-') ? 'GIF' : 'STICKER';
    if (owner.keyboardState().selectedTab !== tab) await input(owner, `media-tab-${tab}`);
  }
  await new Promise<void>((resolve: () => void) => setTimeout(resolve, 200));
  const revision: number = owner.uiCount(control);
  const sequence: number = ++uiSequence;
  const request: InputRequest = { sequence, control, name: control, kind, text };
  hilog.info(0x0B01, 'BenchmarkObserver', 'LTB_UI_REQUEST:%{public}s', JSON.stringify(request));
  for (let tick = 0; tick < 1600; tick++) {
    if (owner.uiCount(control) > revision && (kind !== 'text' || owner.keyboardState().searchQuery === text)) {
      uiRequests.push(sequence); return;
    }
    await new Promise<void>((resolve: () => void) => setTimeout(resolve, 25));
  }
  throw new Error(`Visible control callback missing: ${control}`);
}

let observerRan: boolean = false;

function emit(
  owner: MediaKeyboardPageOwner,
  caseId: string,
  ownerAction: string,
  given: MediaGivenEvidence,
  before: Object,
  after: Object,
  effects: MediaRuntimeEffect[]
): void {
  const record: MediaObservationRecord = {
    caseId,
    productionEntrypoint: `Index.owner.${ownerAction}`,
    ownerAction,
    ownerId: owner.ownerId,
    entryLifecycle: 'Index.aboutToAppear',
    given,
    before,
    after,
    effects,
    availability: 'executed_arkvm_entryability_arkui_page_owner',
    uiInteractionMode: 'real_ui', uiRequestSequences: [...uiRequests]
  };
  uiRequests = [];
  hilog.info(0x0B01, 'BenchmarkObserver', 'BENCHMARK_CASE:%{public}s', JSON.stringify(record));
}

function confirmationState(owner: MediaKeyboardPageOwner): ConfirmationState {
  return { confirmation: owner.confirmation() };
}

function gifInput(page: GifPageResult): GifRepositoryInput {
  if (page.failed) return { result: 'network_failure' };
  return { result: 'success', gifIds: [...page.ids], hasMore: page.hasMore };
}

export async function runMediaSemanticObserver(owner: MediaKeyboardPageOwner): Promise<void> {
  if (observerRan) return;
  observerRan = true;
  const leaf: MediaKeyboardEnvironment = owner.externalLeaf();
  const sticker: KeyboardSticker = { packId: 'pack-1', packKey: 'key-1', stickerId: 7 };
  owner.configureStickers([sticker, { packId: 'pack-2', packKey: 'key-2', stickerId: 9 }]);

  leaf.configureTabs(['GIF', 'EMOJI', 'STICKER']);
  leaf.resetEffects();
  owner.reopen();
  let beforeKeyboard: MediaKeyboardState = owner.keyboardState();
  let cursor: number = leaf.effectCursor();
  await input(owner, 'open-media');
  emit(owner, 'mk_state_001_initialize_tabs', 'initializeKeyboard', {
    repositoryTabs: leaf.configuredTabs(),
    initialTab: beforeKeyboard.initialized ? beforeKeyboard.selectedTab : null
  }, beforeKeyboard, owner.keyboardState(), leaf.effectsAfter(cursor));

  leaf.configureTabs(['EMOJI', 'STICKER', 'GIF']);
  owner.reopen();
  await input(owner, 'open-media');
  await input(owner, 'media-tab-GIF');
  leaf.resetEffects();
  beforeKeyboard = owner.keyboardState();
  cursor = leaf.effectCursor();
  owner.restrictTabs(['EMOJI']);
  emit(owner, 'mk_state_002_restrict_fallback', 'restrictTabs', {
    offeredTabs: beforeKeyboard.offeredTabs,
    preferredTab: beforeKeyboard.preferredTab,
    restrictedTo: beforeKeyboard.restrictedTo
  }, beforeKeyboard, owner.keyboardState(), leaf.effectsAfter(cursor));

  owner.reopen();
  await input(owner, 'open-media');
  await input(owner, 'media-tab-GIF');
  owner.restrictTabs(['EMOJI']);
  leaf.resetEffects();
  beforeKeyboard = owner.keyboardState();
  cursor = leaf.effectCursor();
  owner.restrictTabs(null);
  emit(owner, 'mk_state_003_lift_restriction', 'restrictTabs', {
    offeredTabs: beforeKeyboard.offeredTabs,
    preferredTab: beforeKeyboard.preferredTab,
    restrictedTo: beforeKeyboard.restrictedTo
  }, beforeKeyboard, owner.keyboardState(), leaf.effectsAfter(cursor));

  owner.reopen();
  await input(owner, 'open-media');
  await input(owner, 'media-search', 'text', 'cats');
  leaf.resetEffects();
  beforeKeyboard = owner.keyboardState();
  cursor = leaf.effectCursor();
  await input(owner, 'media-tab-GIF');
  emit(owner, 'mk_state_004_tab_clears_query', 'selectTab', {
    availableTabs: beforeKeyboard.availableTabs,
    selectedTab: beforeKeyboard.selectedTab,
    searchActive: beforeKeyboard.searchActive,
    searchQuery: beforeKeyboard.searchQuery
  }, beforeKeyboard, owner.keyboardState(), leaf.effectsAfter(cursor));

  owner.reopen();
  leaf.configureGifPage(0, { failed: true, ids: [], hasMore: false });
  leaf.resetEffects();
  let beforeGif: GifState = owner.gifState();
  cursor = leaf.effectCursor();
  await input(owner, 'gif-load');
  emit(owner, 'mk_state_005_gif_initial_failure', 'loadFirstGifPage', {
    gifs: beforeGif.gifs,
    hasMore: beforeGif.hasMore,
    repositoryFirstPage: gifInput(leaf.configuredGifPage(0))
  }, beforeGif, owner.gifState(), leaf.effectsAfter(cursor));

  owner.reopen();
  leaf.configureGifPage(0, { failed: true, ids: [], hasMore: false });
  await input(owner, 'gif-load');
  leaf.configureGifPage(0, { failed: false, ids: ['g1', 'g2'], hasMore: true });
  leaf.resetEffects();
  beforeGif = owner.gifState();
  cursor = leaf.effectCursor();
  await input(owner, 'gif-retry');
  emit(owner, 'mk_state_006_gif_retry_recovery', 'retryGifLoad', {
    gifs: beforeGif.gifs,
    loadFailed: beforeGif.loadFailed,
    hasMore: beforeGif.hasMore,
    repositoryFirstPage: gifInput(leaf.configuredGifPage(0))
  }, beforeGif, owner.gifState(), leaf.effectsAfter(cursor));

  owner.reopen();
  leaf.configureGifPage(0, { failed: false, ids: ['g1', 'g2'], hasMore: true });
  await input(owner, 'gif-load');
  leaf.configureGifPage(2, { failed: false, ids: ['g3'], hasMore: false });
  leaf.resetEffects();
  beforeGif = owner.gifState();
  cursor = leaf.effectCursor();
  await input(owner, 'gif-more');
  emit(owner, 'mk_state_007_gif_pagination', 'loadMoreGifs', {
    gifs: beforeGif.gifs,
    hasMore: beforeGif.hasMore,
    loadFailed: beforeGif.loadFailed,
    repositoryNextPage: gifInput(leaf.configuredGifPage(2))
  }, beforeGif, owner.gifState(), leaf.effectsAfter(cursor));

  owner.reopen();
  leaf.resetEffects();
  let beforeConfirmation: ConfirmationState = confirmationState(owner);
  cursor = leaf.effectCursor();
  await input(owner, 'sticker-7');
  emit(owner, 'mk_state_008_sticker_tap_defers_send', 'tapSticker', {
    sticker,
    confirmation: beforeConfirmation.confirmation
  }, beforeConfirmation, confirmationState(owner), leaf.effectsAfter(cursor));

  owner.reopen();
  await input(owner, 'sticker-7');
  leaf.resetEffects();
  beforeConfirmation = confirmationState(owner);
  cursor = leaf.effectCursor();
  if (owner.confirmation() !== null) await input(owner, 'sticker-cancel');
  emit(owner, 'mk_state_009_confirmation_cancel', 'cancelStickerConfirmation', {
    confirmation: beforeConfirmation.confirmation
  }, beforeConfirmation, confirmationState(owner), leaf.effectsAfter(cursor));

  owner.reopen();
  await input(owner, 'sticker-7');
  leaf.resetEffects();
  beforeConfirmation = confirmationState(owner);
  cursor = leaf.effectCursor();
  if (owner.confirmation() !== null) await input(owner, 'sticker-send');
  emit(owner, 'mk_state_010_confirmation_send_once', 'confirmStickerSend', {
    confirmation: beforeConfirmation.confirmation
  }, beforeConfirmation, confirmationState(owner), leaf.effectsAfter(cursor));

  leaf.configureTabs(['EMOJI', 'STICKER', 'GIF']);
  owner.reopen();
  await input(owner, 'open-media');
  await input(owner, 'media-tab-GIF');
  leaf.resetEffects();
  beforeKeyboard = owner.keyboardState();
  cursor = leaf.effectCursor();
  owner.restrictTabs(['EMOJI', 'GIF']);
  emit(owner, 'mk_state_011_restrict_preserves_included_tab', 'restrictTabs', {
    offeredTabs: beforeKeyboard.offeredTabs,
    preferredTab: beforeKeyboard.preferredTab,
    restrictedTo: beforeKeyboard.restrictedTo
  }, beforeKeyboard, owner.keyboardState(), leaf.effectsAfter(cursor));

  owner.reopen();
  leaf.configureGifPage(0, { failed: false, ids: ['g1', 'g2'], hasMore: true });
  await input(owner, 'gif-load');
  leaf.configureGifPage(2, { failed: true, ids: [], hasMore: false });
  leaf.resetEffects();
  beforeGif = owner.gifState();
  cursor = leaf.effectCursor();
  await input(owner, 'gif-more');
  emit(owner, 'mk_state_012_gif_load_more_failure', 'loadMoreGifs', {
    gifs: beforeGif.gifs,
    hasMore: beforeGif.hasMore,
    loadFailed: beforeGif.loadFailed,
    repositoryNextPage: gifInput(leaf.configuredGifPage(2))
  }, beforeGif, owner.gifState(), leaf.effectsAfter(cursor));

  const secondSticker: KeyboardSticker = { packId: 'pack-2', packKey: 'key-2', stickerId: 9 };
  owner.reopen();
  await input(owner, 'sticker-7');
  leaf.resetEffects();
  beforeConfirmation = confirmationState(owner);
  cursor = leaf.effectCursor();
  await input(owner, 'sticker-9');
  emit(owner, 'mk_state_013_sticker_replace_pending_confirmation', 'tapSticker', {
    sticker: secondSticker,
    confirmation: beforeConfirmation.confirmation
  }, beforeConfirmation, confirmationState(owner), leaf.effectsAfter(cursor));

  hilog.info(0x0B01, 'BenchmarkObserver', 'BENCHMARK_COMPLETE:01_media_keyboard');
}

