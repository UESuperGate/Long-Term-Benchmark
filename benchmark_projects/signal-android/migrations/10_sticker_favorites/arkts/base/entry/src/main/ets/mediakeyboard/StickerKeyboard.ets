/* Port of media-keyboard StickerKeyboardRepository, StickerPageViewModel, SignalStickerKeyboardRepository, ConversationFragment (v8.30.3), before favorites. */
import { StickerLocator, StickerPackRecord, StickerRecord } from '../core/SignalModels';
import {
  AppDependencies,
  DbObserverCallback,
  SignalDatabase,
  SignalDispatchers
} from '../database/StickerTables';
import {
  StickerManagementRepository,
  StickerPreviewBottomSheet
} from '../stickers/StickerFavorites';

export class KeyboardSticker {
  packId: string;
  packKey: string | null;
  stickerId: number;
  emoji: string | null;

  constructor(packId: string, packKey: string | null, stickerId: number, emoji: string | null) {
    this.packId = packId;
    this.packKey = packKey;
    this.stickerId = stickerId;
    this.emoji = emoji;
  }
}

export class KeyboardStickerPack {
  static readonly RECENT_PACK_ID: string = 'media-keyboard-recents';

  id: string;
  packKey: string | null;
  title: string | null;
  stickers: KeyboardSticker[];

  constructor(id: string, packKey: string | null, title: string | null, stickers: KeyboardSticker[]) {
    this.id = id;
    this.packKey = packKey;
    this.title = title;
    this.stickers = stickers;
  }
}

export class ConfirmRemovePack {
  packId: string;
  packKey: string;
  constructor(packId: string, packKey: string) {
    this.packId = packId;
    this.packKey = packKey;
  }
}

export class MediaKeyboardAction {
  kind: string;
  sticker: KeyboardSticker | null;
  packId: string;
  packKey: string;

  constructor(kind: string, sticker: KeyboardSticker | null = null, packId: string = '', packKey: string = '') {
    this.kind = kind;
    this.sticker = sticker;
    this.packId = packId;
    this.packKey = packKey;
  }
}

export interface KeyboardSubscription {
  close(): void;
}

class KbObserver implements DbObserverCallback {
  private emit: () => void;
  constructor(emit: () => void) { this.emit = emit; }
  onChanged(): void { this.emit(); }
}

class KbSubscriptionHandle implements KeyboardSubscription {
  private observer: KbObserver;
  constructor(observer: KbObserver) { this.observer = observer; }
  close(): void { AppDependencies.databaseObserver.unregisterObserver(this.observer); }
}

export class SignalStickerKeyboardRepository {
  private static readonly RECENT_LIMIT: number = 24;

  observeStickerPacks(onPacks: (packs: KeyboardStickerPack[]) => void): KeyboardSubscription {
    const emit = (): void => {
      const packs = this.loadStickerPacks();
      AppDependencies.mainScheduler.post(() => onPacks(packs));
    };
    const observer = new KbObserver(emit);
    AppDependencies.databaseObserver.registerStickerObserver(observer);
    AppDependencies.databaseObserver.registerStickerPackObserver(observer);
    AppDependencies.backgroundExecutor.execute(() => emit());
    return new KbSubscriptionHandle(observer);
  }

  onStickerUsed(sticker: KeyboardSticker): void {
    SignalDispatchers.executeIo(() => {
      SignalDatabase.stickers.updateStickerLastUsedTime(
        sticker.packId,
        sticker.stickerId,
        AppDependencies.clock.currentTimeMillis()
      );
    });
  }

  clearRecentStickers(): void {
    SignalDispatchers.executeIo(() => {
      SignalDatabase.stickers.clearRecentlyUsedStickers();
    });
  }

  private loadStickerPacks(): KeyboardStickerPack[] {
    const stickerTable = SignalDatabase.stickers;
    const packs = stickerTable.getInstalledStickerPacks().map((p: StickerPackRecord) => this.packToKeyboard(p));
    const recents = stickerTable.getRecentlyUsedStickers(SignalStickerKeyboardRepository.RECENT_LIMIT);
    if (recents.length === 0) {
      return packs;
    }
    const recentPack = new KeyboardStickerPack(
      KeyboardStickerPack.RECENT_PACK_ID,
      null,
      'StickerKeyboard__recently_used',
      recents.map((s: StickerRecord) => this.recordToKeyboard(s))
    );
    return [recentPack, ...packs];
  }

  searchStickerPacks(query: string): KeyboardStickerPack[] {
    const stickerTable = SignalDatabase.stickers;
    const matchingStickers = stickerTable.getStickersByEmoji(query);
    const qLower = query.toLowerCase();
    const matchingPacks: KeyboardStickerPack[] = [];
    for (const p of stickerTable.getInstalledStickerPacks()) {
      if (p.title.toLowerCase().includes(qLower) || p.author.toLowerCase().includes(qLower)) {
        matchingPacks.push(this.packToKeyboard(p));
      }
    }
    if (matchingStickers.length === 0) {
      return matchingPacks;
    }
    return [
      new KeyboardStickerPack(
        'search-legacy',
        null,
        null,
        matchingStickers.map((s: StickerRecord) => this.recordToKeyboard(s))
      ),
      ...matchingPacks
    ];
  }

  private packToKeyboard(pack: StickerPackRecord): KeyboardStickerPack {
    const stickers = SignalDatabase.stickers.getStickersForPack(pack.packId).map((s: StickerRecord) => this.recordToKeyboard(s));
    return new KeyboardStickerPack(pack.packId, pack.packKey, pack.title.trim() === '' ? null : pack.title, stickers);
  }

  private recordToKeyboard(r: StickerRecord): KeyboardSticker {
    return new KeyboardSticker(r.packId, r.packKey, r.stickerId, r.emoji.trim() === '' ? null : r.emoji);
  }
}

export class StickerPageState {
  packs: KeyboardStickerPack[] = [];
  selectedPackId: string | null = null;
  confirmRemovePack: ConfirmRemovePack | null = null;
  searchQuery: string = '';

  get hasNoSearchResults(): boolean {
    return this.searchQuery !== '' && this.packs.length === 0;
  }
}

export class StickerPageViewModel {
  private repository: SignalStickerKeyboardRepository;
  private emitAction: (action: MediaKeyboardAction) => void;
  state: StickerPageState = new StickerPageState();
  private subscription: KeyboardSubscription | null = null;

  constructor(repository: SignalStickerKeyboardRepository, emitAction: (action: MediaKeyboardAction) => void) {
    this.repository = repository;
    this.emitAction = emitAction;
    this.subscribePacks();
  }

  private subscribePacks(): void {
    if (this.subscription !== null) {
      this.subscription.close();
    }
    this.subscription = this.repository.observeStickerPacks((packs: KeyboardStickerPack[]) => {
      if (this.state.searchQuery === '') {
        SignalDispatchers.main(() => this.applyPacksUpdated(packs, ''));
      } else {
        this.refreshSearch(this.state.searchQuery);
      }
    });
  }

  private refreshSearch(trimmedQuery: string): void {
    SignalDispatchers.io(
      () => this.repository.searchStickerPacks(trimmedQuery),
      (packs: KeyboardStickerPack[]) => {
        if (this.state.searchQuery === trimmedQuery) {
          this.applyPacksUpdated(packs, trimmedQuery);
        }
      }
    );
  }

  private applyPacksUpdated(packs: KeyboardStickerPack[], searchQuery: string): void {
    let selected = this.state.selectedPackId;
    if (selected === null || !packs.some((p: KeyboardStickerPack) => p.id === selected)) {
      selected = packs.length > 0 ? packs[0].id : null;
    }
    this.state.packs = packs;
    this.state.selectedPackId = selected;
    this.state.searchQuery = searchQuery;
  }

  onSearchQueryChanged(query: string): void {
    const trimmed = query.trim();
    if (trimmed === '') {
      this.state.searchQuery = '';
      this.subscribePacks();
    } else {
      this.state.searchQuery = trimmed;
      this.refreshSearch(trimmed);
    }
  }

  onPackSelected(packId: string): void {
    SignalDispatchers.main(() => {
      this.state.selectedPackId = packId;
    });
  }

  onStickerLongPressed(sticker: KeyboardSticker): void {
    SignalDispatchers.main(() => this.emitAction(new MediaKeyboardAction('StickerSelected', sticker)));
  }

  onStickerSendClicked(sticker: KeyboardSticker): void {
    SignalDispatchers.main(() => {
      this.repository.onStickerUsed(sticker);
      this.emitAction(new MediaKeyboardAction('StickerSendClicked', sticker));
    });
  }

  onRemoveStickerPackClicked(packId: string, packKey: string): void {
    SignalDispatchers.main(() => {
      this.state.confirmRemovePack = new ConfirmRemovePack(packId, packKey);
    });
  }

  onRemoveStickerPackConfirmed(): void {
    SignalDispatchers.main(() => {
      const pack = this.state.confirmRemovePack;
      this.state.confirmRemovePack = null;
      if (pack !== null) {
        this.emitAction(new MediaKeyboardAction('RemoveStickerPackConfirmed', null, pack.packId, pack.packKey));
      }
    });
  }

  onRemoveStickerPackCanceled(): void {
    SignalDispatchers.main(() => {
      this.state.confirmRemovePack = null;
    });
  }

  onClearRecentStickersClicked(): void {
    SignalDispatchers.main(() => this.repository.clearRecentStickers());
  }

  onCleared(): void {
    if (this.subscription !== null) {
      this.subscription.close();
    }
  }
}

export class ConversationFragment {
  keyboard: StickerPageViewModel | null = null;
  previewSheet: StickerPreviewBottomSheet | null = null;

  openStickerKeyboard(): void {
    if (this.keyboard !== null) {
      return;
    }
    this.keyboard = new StickerPageViewModel(new SignalStickerKeyboardRepository(), (action: MediaKeyboardAction) =>
      this.onMediaKeyboardAction(action)
    );
  }

  closeStickerKeyboard(): void {
    if (this.keyboard !== null) {
      this.keyboard.onCleared();
      this.keyboard = null;
    }
  }

  openStickerPreview(locator: StickerLocator): void {
    if (this.previewSheet !== null) {
      this.previewSheet.dismissAllowingStateLoss();
    }
    this.previewSheet = StickerPreviewBottomSheet.show(locator, (dismissed: StickerPreviewBottomSheet) => {
      if (this.previewSheet === dismissed) {
        this.previewSheet = null;
      }
    });
  }

  private onMediaKeyboardAction(action: MediaKeyboardAction): void {
    if (action.kind === 'StickerSelected' && action.sticker !== null) {
      const s = action.sticker;
      if (s.packKey === null) return;
      this.openStickerPreview(new StickerLocator(s.packId, s.packKey, s.stickerId, s.emoji ?? ''));
    } else if (action.kind === 'StickerSendClicked' && action.sticker !== null) {
      const s = action.sticker;
      if (s.packKey === null) return;
      AppDependencies.messageSender.sendSticker(s.packId, s.packKey, s.stickerId, s.emoji ?? '');
    } else if (action.kind === 'ViewStickerPackClicked') {
      const extras: Record<string, Object | null> = {};
      extras['packId'] = action.packId;
      extras['packKey'] = action.packKey;
      AppDependencies.platformUi.startActivity('StickerPackPreviewActivityV2', extras);
    } else if (action.kind === 'RemoveStickerPackConfirmed') {
      SignalDispatchers.main(() => {
        const map = new Map<string, string>();
        map.set(action.packId, action.packKey);
        SignalDispatchers.io(() => { StickerManagementRepository.uninstallStickerPacks(map); return 0; }, (_v: number) => {});
      });
    }
  }
}
