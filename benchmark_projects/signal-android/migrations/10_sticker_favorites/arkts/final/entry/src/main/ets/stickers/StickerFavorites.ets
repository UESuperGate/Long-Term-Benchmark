/* Port of StickerFavoriteRepository, StickerPreviewViewModel/Sheet, StickerManagementRepository/ViewModel/Activity (v8.33.2). */
import { StickerLocator, StickerPackRecord } from '../core/SignalModels';
import {
  AppDependencies,
  BlessedPacks,
  DbObserverCallback,
  MultiDeviceStickerPackOperationJob,
  RemoteConfig,
  SignalDatabase,
  SignalDispatchers,
  SignalStore,
  StickerPackDownloadJob,
  StickerTables
} from '../database/StickerTables';

export enum SetFavoriteResult {
  SUCCESS = 'SUCCESS',
  LIMIT_REACHED = 'LIMIT_REACHED',
  FAILURE = 'FAILURE'
}

export class StickerFavoriteRepository {
  static isFavorite(packId: string, stickerId: number): boolean {
    const value = SignalDatabase.stickers.isFavorite(packId, stickerId);
    return value === true;
  }

  static setFavorite(packId: string, packKey: string, stickerId: number, favorited: boolean): SetFavoriteResult {
    const stickers = SignalDatabase.stickers;
    const isFav = stickers.isFavorite(packId, stickerId);
    const isMissingStickerFile = !stickers.hasStickerFile(packId, stickerId);

    if (favorited && isFav !== true && stickers.getFavoriteCount() >= StickerTables.MAX_FAVORITES) {
      return SetFavoriteResult.LIMIT_REACHED;
    }

    if (isFav !== null && (!favorited || !isMissingStickerFile)) {
      stickers.setFavorite(packId, stickerId, favorited);
      return SetFavoriteResult.SUCCESS;
    } else {
      const attachment = SignalDatabase.attachments.getDownloadedStickerAttachment(packId, stickerId);
      if (attachment === null) {
        return SetFavoriteResult.FAILURE;
      }
      try {
        const data = SignalDatabase.attachments.getAttachmentStream(attachment);
        stickers.insertFavorite(
          packId,
          packKey,
          stickerId,
          attachment.stickerLocator !== null ? attachment.stickerLocator.emoji : '',
          attachment.contentType,
          data
        );
        return SetFavoriteResult.SUCCESS;
      } catch (_e) {
        return SetFavoriteResult.FAILURE;
      }
    }
  }
}

export enum StickerPreviewAction {
  AddedToFavorites = 'AddedToFavorites',
  RemovedFromFavorites = 'RemovedFromFavorites',
  FavoritesLimitReached = 'FavoritesLimitReached'
}

export class StickerPreviewState {
  isFavorite: boolean | null;
  showRemoveFavoriteDialog: boolean;

  constructor(isFavorite: boolean | null = null, showRemoveFavoriteDialog: boolean = false) {
    this.isFavorite = isFavorite;
    this.showRemoveFavoriteDialog = showRemoveFavoriteDialog;
  }
}

export class StickerPreviewViewModel {
  private packId: string;
  private packKey: string;
  private stickerId: number;
  private onAction: (action: StickerPreviewAction) => void;
  state: StickerPreviewState = new StickerPreviewState();

  constructor(packId: string, packKey: string, stickerId: number, onAction: (action: StickerPreviewAction) => void) {
    this.packId = packId;
    this.packKey = packKey;
    this.stickerId = stickerId;
    this.onAction = onAction;
    this.initialize();
  }

  private initialize(): void {
    SignalDispatchers.main(() => this.loadFavorited());
  }

  onFavoriteClick(): void {
    SignalDispatchers.main(() => {
      if (this.state.isFavorite === true) {
        this.state = new StickerPreviewState(true, true);
      } else if (this.state.isFavorite === false) {
        this.setFavorite(true);
      }
    });
  }

  onRemoveFavoriteConfirmed(): void {
    SignalDispatchers.main(() => {
      this.state = new StickerPreviewState(this.state.isFavorite, false);
      this.setFavorite(false);
    });
  }

  onRemoveFavoriteCanceled(): void {
    SignalDispatchers.main(() => {
      this.state = new StickerPreviewState(this.state.isFavorite, false);
    });
  }

  private setFavorite(isFavorite: boolean): void {
    SignalDispatchers.io(
      () => StickerFavoriteRepository.setFavorite(this.packId, this.packKey, this.stickerId, isFavorite),
      (result: SetFavoriteResult) => {
        if (result === SetFavoriteResult.SUCCESS) {
          this.state = new StickerPreviewState(isFavorite, false);
          this.onAction(isFavorite ? StickerPreviewAction.AddedToFavorites : StickerPreviewAction.RemovedFromFavorites);
        } else if (result === SetFavoriteResult.LIMIT_REACHED) {
          this.onAction(StickerPreviewAction.FavoritesLimitReached);
        } else {
          this.loadFavorited();
        }
      }
    );
  }

  private loadFavorited(): void {
    SignalDispatchers.io(
      () => StickerFavoriteRepository.isFavorite(this.packId, this.stickerId),
      (isFavorited: boolean) => {
        this.state = new StickerPreviewState(isFavorited, this.state.showRemoveFavoriteDialog);
      }
    );
  }
}

export class StickerPreviewBottomSheet {
  sticker: StickerLocator;
  private onDismissed: (sheet: StickerPreviewBottomSheet) => void;
  isShowing: boolean = true;
  viewModel: StickerPreviewViewModel;

  private constructor(sticker: StickerLocator, onDismissed: (sheet: StickerPreviewBottomSheet) => void) {
    this.sticker = sticker;
    this.onDismissed = onDismissed;
    this.viewModel = new StickerPreviewViewModel(sticker.packId, sticker.packKey, sticker.stickerId, (action: StickerPreviewAction) =>
      this.handleAction(action)
    );
  }

  static show(stickerLocator: StickerLocator, onDismissed: (sheet: StickerPreviewBottomSheet) => void): StickerPreviewBottomSheet {
    return new StickerPreviewBottomSheet(stickerLocator, onDismissed);
  }

  get shownFavorite(): boolean | null {
    return RemoteConfig.internalUser ? this.viewModel.state.isFavorite : null;
  }

  get showRemoveFavoriteDialog(): boolean {
    return this.viewModel.state.showRemoveFavoriteDialog;
  }

  onFavoriteClick(): void { this.viewModel.onFavoriteClick(); }
  onRemoveFavoriteConfirm(): void { this.viewModel.onRemoveFavoriteConfirmed(); }
  onRemoveFavoriteDeny(): void { this.viewModel.onRemoveFavoriteCanceled(); }

  private handleAction(action: StickerPreviewAction): void {
    if (action === StickerPreviewAction.AddedToFavorites) {
      this.showSnackbar('StickerFavorites__added_to_favorites', []);
    } else if (action === StickerPreviewAction.RemovedFromFavorites) {
      this.showSnackbar('StickerFavorites__removed_from_favorites', []);
    } else if (action === StickerPreviewAction.FavoritesLimitReached) {
      this.showSnackbar('StickerFavorites__favorites_limit_reached', [StickerTables.MAX_FAVORITES]);
    }
  }

  private showSnackbar(message: string, args: Object[]): void {
    AppDependencies.platformUi.showSnackbar(message, args);
    this.dismissAllowingStateLoss();
  }

  dismissAllowingStateLoss(): void {
    if (this.isShowing) {
      this.isShowing = false;
      this.onDismissed(this);
    }
  }
}

export interface ManageSubscription {
  close(): void;
}

class ManageObserver implements DbObserverCallback {
  private emit: () => void;
  constructor(emit: () => void) { this.emit = emit; }
  onChanged(): void { this.emit(); }
}

class ManageSubscriptionHandle implements ManageSubscription {
  private observer: ManageObserver;
  constructor(observer: ManageObserver) { this.observer = observer; }
  close(): void { AppDependencies.databaseObserver.unregisterObserver(this.observer); }
}

export class StickerPacksResult {
  installedPacks: StickerPackRecord[];
  availablePacks: StickerPackRecord[];
  blessedPacks: StickerPackRecord[];
  sortOrderByPackId: Map<string, number>;

  constructor(
    installedPacks: StickerPackRecord[],
    availablePacks: StickerPackRecord[],
    blessedPacks: StickerPackRecord[],
    sortOrderByPackId: Map<string, number>
  ) {
    this.installedPacks = installedPacks;
    this.availablePacks = availablePacks;
    this.blessedPacks = blessedPacks;
    this.sortOrderByPackId = sortOrderByPackId;
  }
}

export class StickerManagementRepository {
  static getStickerPacks(onResult: (result: StickerPacksResult) => void): ManageSubscription {
    const emit = (): void => {
      StickerManagementRepository.deleteOrphanedStickerPacks();
      const result = StickerManagementRepository.loadStickerPacks();
      AppDependencies.mainScheduler.post(() => onResult(result));
    };
    const observer = new ManageObserver(emit);
    AppDependencies.databaseObserver.registerStickerPackObserver(observer);
    AppDependencies.backgroundExecutor.execute(() => emit());
    return new ManageSubscriptionHandle(observer);
  }

  private static loadStickerPacks(): StickerPacksResult {
    const installedPacks: StickerPackRecord[] = [];
    const availablePacks: StickerPackRecord[] = [];
    const blessedPacks: StickerPackRecord[] = [];
    const sortOrder = new Map<string, number>();
    const all = SignalDatabase.stickers.getAllStickerPacks();
    for (let i = 0; i < all.length; i++) {
      const record = all[i];
      if (BlessedPacks.contains(record.packId)) {
        blessedPacks.push(record);
      } else if (record.isInstalled) {
        installedPacks.push(record);
      } else if (!record.isHidden) {
        availablePacks.push(record);
      }
      sortOrder.set(record.packId, i);
    }
    return new StickerPacksResult(installedPacks, availablePacks, blessedPacks, sortOrder);
  }

  static deleteOrphanedStickerPacks(): void {
    SignalDatabase.stickers.deleteOrphanedPacks();
  }

  static fetchUnretrievedReferencePacks(): void {
    for (const pair of SignalDatabase.attachments.getUnavailableStickerPacks()) {
      AppDependencies.jobManager.add(StickerPackDownloadJob.forReference(pair.packId, pair.packKey));
    }
  }

  static uninstallStickerPacks(packKeysById: Map<string, string>): void {
    const ids: string[] = [];
    packKeysById.forEach((_key: string, id: string) => ids.push(id));
    SignalDatabase.stickers.uninstallPacks(ids);
    if (SignalStore.isMultiDevice) {
      packKeysById.forEach((packKey: string, packId: string) => {
        AppDependencies.jobManager.add(new MultiDeviceStickerPackOperationJob(packId, packKey, 'REMOVE'));
      });
    }
  }

  static hideStickerPack(packId: string, packKey: string): void {
    const uninstalled = SignalDatabase.stickers.hidePack(packId);
    if (uninstalled && SignalStore.isMultiDevice) {
      AppDependencies.jobManager.add(new MultiDeviceStickerPackOperationJob(packId, packKey, 'REMOVE'));
    }
  }

  static unhideStickerPack(packId: string): void {
    SignalDatabase.stickers.unhidePack(packId);
  }
}

export enum DownloadStatus {
  NotDownloaded = 'NotDownloaded',
  InProgress = 'InProgress',
  Downloaded = 'Downloaded'
}

export class StickerPackItem {
  record: StickerPackRecord;
  isBlessed: boolean;
  downloadStatus: DownloadStatus;

  constructor(record: StickerPackRecord, isBlessed: boolean, downloadStatus: DownloadStatus) {
    this.record = record;
    this.isBlessed = isBlessed;
    this.downloadStatus = downloadStatus;
  }

  get id(): string { return this.record.packId; }
  get key(): string { return this.record.packKey; }
  get isInstalled(): boolean { return this.record.isInstalled; }
}

export class ManagePrompt {
  kind: string;
  packIds: string[];
  pack: StickerPackItem | null;

  constructor(kind: string, packIds: string[], pack: StickerPackItem | null) {
    this.kind = kind;
    this.packIds = packIds;
    this.pack = pack;
  }
}

export class ManageConfirmation {
  kind: string;
  packTitle: string;
  count: number;
  packId: string;

  constructor(kind: string, packTitle: string, count: number, packId: string) {
    this.kind = kind;
    this.packTitle = packTitle;
    this.count = count;
    this.packId = packId;
  }
}

export class ScreenDialog {
  title: string;
  titleArgs: Object[];
  body: string;
  confirm: string;

  constructor(title: string, titleArgs: Object[], body: string, confirm: string) {
    this.title = title;
    this.titleArgs = titleArgs;
    this.body = body;
    this.confirm = confirm;
  }
}

export class ScreenSnackbar {
  message: string;
  args: Object[];
  actionLabel: string | null;

  constructor(message: string, args: Object[], actionLabel: string | null) {
    this.message = message;
    this.args = args;
    this.actionLabel = actionLabel;
  }
}

export class StickerManagementUiState {
  blessedPacks: StickerPackItem[] = [];
  notBlessedPacks: StickerPackItem[] = [];
  installedPacks: StickerPackItem[] = [];
  multiSelectEnabled: boolean = false;
  selectedPackIds: string[] = [];
  userPrompt: ManagePrompt | null = null;
  actionConfirmation: ManageConfirmation | null = null;
}

export class StickerManagementViewModel {
  uiState: StickerManagementUiState = new StickerManagementUiState();
  private downloadStatusByPackId: Map<string, DownloadStatus> = new Map<string, DownloadStatus>();
  private stickerPacksResult: StickerPacksResult | null = null;
  private subscription: ManageSubscription | null = null;

  constructor() {
    SignalDispatchers.main(() => {
      StickerManagementRepository.fetchUnretrievedReferencePacks();
      this.subscription = StickerManagementRepository.getStickerPacks((res: StickerPacksResult) => {
        this.stickerPacksResult = res;
        this.onPacksOrStatusesChanged();
      });
    });
  }

  onScreenVisible(): void {
    SignalDispatchers.io(() => { StickerManagementRepository.deleteOrphanedStickerPacks(); return 0; }, (_v: number) => {});
  }

  private onPacksOrStatusesChanged(): void {
    const res = this.stickerPacksResult;
    if (res === null) {
      return;
    }
    const allRecords: StickerPackRecord[] = [];
    for (const r of res.blessedPacks) allRecords.push(r);
    for (const r of res.availablePacks) allRecords.push(r);
    for (const r of res.installedPacks) allRecords.push(r);

    const installedIdsToClear: string[] = [];
    for (const r of allRecords) {
      if (r.isInstalled && this.downloadStatusByPackId.has(r.packId)) {
        installedIdsToClear.push(r.packId);
      }
    }
    if (installedIdsToClear.length > 0) {
      for (const pid of installedIdsToClear) {
        this.downloadStatusByPackId.delete(pid);
      }
      this.onPacksOrStatusesChanged();
      return;
    }

    const allPacks = allRecords.map((record: StickerPackRecord) => {
      const status = record.isInstalled
        ? DownloadStatus.Downloaded
        : (this.downloadStatusByPackId.get(record.packId) ?? DownloadStatus.NotDownloaded);
      return new StickerPackItem(record, BlessedPacks.contains(record.packId), status);
    });
    allPacks.sort((a: StickerPackItem, b: StickerPackItem) =>
      (res.sortOrderByPackId.get(a.id) ?? 0) - (res.sortOrderByPackId.get(b.id) ?? 0)
    );

    const blessed: StickerPackItem[] = [];
    const notBlessed: StickerPackItem[] = [];
    const installed: StickerPackItem[] = [];
    for (const p of allPacks) {
      if (p.isBlessed) blessed.push(p);
      else notBlessed.push(p);
      if (p.isInstalled) installed.push(p);
    }

    this.uiState.blessedPacks = blessed;
    this.uiState.notBlessedPacks = notBlessed;
    this.uiState.installedPacks = installed;
    if (installed.length === 0) {
      this.uiState.multiSelectEnabled = false;
    }
  }

  onUninstallStickerPacksRequested(packIds: string[]): void {
    const installedSet = new Set<string>(this.uiState.installedPacks.map((p: StickerPackItem) => p.id));
    const filtered = packIds.filter((id: string) => installedSet.has(id));
    if (filtered.length === 0) {
      return;
    }
    this.uiState.userPrompt = new ManagePrompt('ConfirmRemovePacks', filtered, null);
  }

  onUninstallStickerPacksConfirmed(packIds: string[]): void {
    this.uiState.userPrompt = null;
    const toRemove = this.uiState.installedPacks.filter((p: StickerPackItem) => packIds.includes(p.id));
    const map = new Map<string, string>();
    for (const p of toRemove) {
      map.set(p.id, p.key);
    }
    SignalDispatchers.main(() => {
      SignalDispatchers.io(
        () => { StickerManagementRepository.uninstallStickerPacks(map); return 0; },
        (_v: number) => {
          this.uiState.actionConfirmation = toRemove.length === 1
            ? new ManageConfirmation('UninstalledPack', toRemove[0].record.title, 1, '')
            : new ManageConfirmation('UninstalledPacks', '', toRemove.length, '');
          this.uiState.selectedPackIds = this.uiState.selectedPackIds.filter((id: string) => !packIds.includes(id));
        }
      );
    });
  }

  onUninstallStickerPacksCanceled(): void {
    this.uiState.userPrompt = null;
  }

  onHideStickerPackRequested(pack: StickerPackItem): void {
    this.uiState.userPrompt = new ManagePrompt('ConfirmHidePack', [], pack);
  }

  onHideStickerPackConfirmed(pack: StickerPackItem): void {
    this.uiState.userPrompt = null;
    SignalDispatchers.main(() => {
      SignalDispatchers.io(
        () => { StickerManagementRepository.hideStickerPack(pack.id, pack.key); return 0; },
        (_v: number) => {
          this.downloadStatusByPackId.delete(pack.id);
          this.onPacksOrStatusesChanged();
          this.uiState.actionConfirmation = new ManageConfirmation('HiddenPack', '', 0, pack.id);
          this.uiState.selectedPackIds = this.uiState.selectedPackIds.filter((id: string) => id !== pack.id);
        }
      );
    });
  }

  onHideStickerPackCanceled(): void {
    this.uiState.userPrompt = null;
  }

  unhideStickerPack(packId: string): void {
    this.uiState.actionConfirmation = null;
    SignalDispatchers.main(() => {
      SignalDispatchers.io(() => { StickerManagementRepository.unhideStickerPack(packId); return 0; }, (_v: number) => {});
    });
  }

  toggleSelection(pack: StickerPackItem): void {
    const exists = this.uiState.selectedPackIds.includes(pack.id);
    const next = exists
      ? this.uiState.selectedPackIds.filter((id: string) => id !== pack.id)
      : [...this.uiState.selectedPackIds, pack.id];
    this.uiState.selectedPackIds = next;
    this.uiState.multiSelectEnabled = next.length > 0;
  }

  onSnackbarDismiss(): void {
    this.uiState.actionConfirmation = null;
  }

  onCleared(): void {
    if (this.subscription !== null) {
      this.subscription.close();
    }
  }
}

export class StickerManagementActivity {
  viewModel: StickerManagementViewModel = new StickerManagementViewModel();

  onCreate(): void {}
  onResume(): void { this.viewModel.onScreenVisible(); }
  onDestroy(): void { this.viewModel.onCleared(); }

  private findPack(packId: string): StickerPackItem | undefined {
    const st = this.viewModel.uiState;
    for (const p of st.blessedPacks) if (p.id === packId) return p;
    for (const p of st.notBlessedPacks) if (p.id === packId) return p;
    for (const p of st.installedPacks) if (p.id === packId) return p;
    return undefined;
  }

  menuItems(pack: StickerPackItem): string[] {
    const items: string[] = ['StickerManagement_menu_send_pack', 'StickerManagement_menu_copy_pack'];
    if (pack.downloadStatus === DownloadStatus.NotDownloaded) {
      items.push('StickerManagement_menu_install_pack');
    }
    if (!pack.isBlessed && pack.downloadStatus !== DownloadStatus.InProgress && RemoteConfig.internalUser) {
      items.push('StickerManagement_menu_hide_pack');
    }
    if (pack.isInstalled) {
      items.push('StickerManagement_menu_remove_pack');
    }
    return items;
  }

  onMenuItemClick(packId: string, item: string): void {
    const pack = this.findPack(packId);
    if (pack === undefined) {
      return;
    }
    if (!this.menuItems(pack).includes(item)) {
      throw new Error(`menu item ${item} is not shown for ${packId}`);
    }
    if (item === 'StickerManagement_menu_hide_pack') {
      this.viewModel.onHideStickerPackRequested(pack);
    } else if (item === 'StickerManagement_menu_remove_pack') {
      this.viewModel.onUninstallStickerPacksRequested([pack.id]);
    } else {
      throw new Error(`menu item ${item} is not part of this slice`);
    }
  }

  get dialog(): ScreenDialog | null {
    const prompt = this.viewModel.uiState.userPrompt;
    if (prompt === null) {
      return null;
    }
    if (prompt.kind === 'ConfirmRemovePacks') {
      return new ScreenDialog(
        'StickerManagement_delete_n_packs_confirmation',
        [prompt.packIds.length],
        'StickerManagement_delete_n_packs_confirmation_body',
        'StickerManagement_menu_remove_pack'
      );
    }
    if (prompt.kind === 'ConfirmHidePack' && prompt.pack !== null) {
      const body = prompt.pack.isInstalled
        ? 'StickerManagement_hide_installed_pack_confirmation_body'
        : 'StickerManagement_hide_pack_confirmation_body';
      return new ScreenDialog('StickerManagement_hide_pack_confirmation', [], body, 'StickerManagement_menu_hide_pack');
    }
    return null;
  }

  onDialogConfirm(): void {
    const prompt = this.viewModel.uiState.userPrompt;
    if (prompt === null) {
      throw new Error('no dialog is shown');
    }
    if (prompt.kind === 'ConfirmRemovePacks') {
      this.viewModel.onUninstallStickerPacksConfirmed(prompt.packIds);
    } else if (prompt.kind === 'ConfirmHidePack' && prompt.pack !== null) {
      this.viewModel.onHideStickerPackConfirmed(prompt.pack);
    }
  }

  onDialogDeny(): void {
    const prompt = this.viewModel.uiState.userPrompt;
    if (prompt === null) {
      throw new Error('no dialog is shown');
    }
    if (prompt.kind === 'ConfirmRemovePacks') {
      this.viewModel.onUninstallStickerPacksCanceled();
    } else if (prompt.kind === 'ConfirmHidePack') {
      this.viewModel.onHideStickerPackCanceled();
    }
  }

  get snackbar(): ScreenSnackbar | null {
    const conf = this.viewModel.uiState.actionConfirmation;
    if (conf === null) {
      return null;
    }
    if (conf.kind === 'UninstalledPack') {
      return new ScreenSnackbar('StickerManagement_deleted_pack_s', [conf.packTitle], null);
    }
    if (conf.kind === 'UninstalledPacks') {
      return new ScreenSnackbar('StickerManagement_deleted_n_packs', [conf.count], null);
    }
    if (conf.kind === 'HiddenPack') {
      return new ScreenSnackbar('StickerManagement_hidden_pack', [], 'StickerManagement_undo');
    }
    return null;
  }

  onSnackbarAction(): void {
    const conf = this.viewModel.uiState.actionConfirmation;
    if (conf !== null && conf.kind === 'HiddenPack') {
      this.viewModel.unhideStickerPack(conf.packId);
    }
  }

  onSnackbarDismissed(): void {
    this.viewModel.onSnackbarDismiss();
  }
}
