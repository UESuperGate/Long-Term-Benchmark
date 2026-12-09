/* Page owner of Signal's sticker screens for ArkTS (v8.33.2). */
import { common } from '@kit.AbilityKit';
import { StickerLocator, StickerRecord } from '../core/SignalModels';
import { AppDependencies, AppDependencyProvider, SignalDatabase } from '../database/StickerTables';
import { ConversationFragment, KeyboardSticker, KeyboardStickerPack } from '../mediakeyboard/StickerKeyboard';
import { StickerManagementActivity, StickerPackItem } from '../stickers/StickerFavorites';
import {
  EffectLog,
  FixtureAccountValues,
  FixtureBlobStore,
  FixtureClock,
  FixtureExecutor,
  FixtureJobManager,
  FixtureMessageSender,
  FixturePlatformUi,
  FixtureRemoteConfig,
  FixtureSqlDatabase,
  FixtureStorageService
} from './sdk/Fixtures';

function reqStr(event: Record<string, Object>, key: string): string {
  const v = event[key];
  if (typeof v !== 'string') {
    throw new Error(`missing string ${key}`);
  }
  return v;
}

function optStr(event: Record<string, Object>, key: string, fallback: string = ''): string {
  const v = event[key];
  return typeof v === 'string' ? v : fallback;
}

function reqNum(event: Record<string, Object>, key: string): number {
  const v = event[key];
  if (typeof v !== 'number') {
    throw new Error(`missing number ${key}`);
  }
  return v;
}

export class StickerScreenOwner {
  private context: common.UIAbilityContext;
  private log: EffectLog = new EffectLog();
  private trace: string[] = [];
  private clock: FixtureClock = new FixtureClock();
  private executor: FixtureExecutor = new FixtureExecutor();
  private database: FixtureSqlDatabase | null = null;
  private blobs: FixtureBlobStore | null = null;
  private conversation: ConversationFragment = new ConversationFragment();
  private management: StickerManagementActivity | null = null;

  constructor(context: common.UIAbilityContext) {
    this.context = context;
  }

  mount(given: Record<string, Object>): void {
    this.trace.push('StickerScreenOwner.mount');
    this.clock = new FixtureClock();
    this.executor = new FixtureExecutor();
    this.database = new FixtureSqlDatabase(given);
    this.blobs = new FixtureBlobStore(given, this.log);
    AppDependencies.init(
      new AppDependencyProvider(
        this.clock,
        this.executor,
        this.clock,
        this.database,
        this.blobs,
        new FixtureRemoteConfig(given),
        new FixtureAccountValues(given),
        new FixtureJobManager(this.log),
        new FixtureStorageService(this.log),
        new FixtureMessageSender(this.log),
        new FixturePlatformUi(this.log)
      )
    );
    this.conversation = new ConversationFragment();
    this.management = null;
    this.log.clear();
  }

  private drainAll(): void {
    while (true) {
      this.clock.drainDue();
      if (!this.executor.drain()) {
        break;
      }
    }
    this.clock.drainDue();
  }

  private findKeyboardSticker(sectionId: string, targetPackId: string, stickerId: number): KeyboardSticker {
    const kb = this.conversation.keyboard;
    if (kb === null) {
      throw new Error('sticker keyboard is not open');
    }
    let pack: KeyboardStickerPack | undefined;
    if (sectionId !== '') {
      pack = kb.state.packs.find((p: KeyboardStickerPack) => p.id === sectionId);
    } else {
      pack = kb.state.packs.find((p: KeyboardStickerPack) =>
        p.stickers.some((s: KeyboardSticker) => s.packId === targetPackId && s.stickerId === stickerId)
      );
    }
    if (pack === undefined) {
      throw new Error('keyboard pack not found');
    }
    const found = pack.stickers.find((s: KeyboardSticker) => s.packId === targetPackId && s.stickerId === stickerId);
    if (found === undefined) {
      throw new Error(`sticker ${targetPackId}/${stickerId} not found`);
    }
    return found;
  }

  async dispatch(event: Record<string, Object>): Promise<void> {
    const name = reqStr(event, 'name');
    this.trace.push(`StickerScreenOwner.${name}`);
    const kb = this.conversation.keyboard;
    const sheet = this.conversation.previewSheet;
    const mgmt = this.management;

    if (name === 'stickerSequence') {
      const rawSteps = event['steps'];
      if (Array.isArray(rawSteps)) {
        const stepsArr = rawSteps as Object[];
        for (let i = 0; i < stepsArr.length; i++) {
          await this.dispatch(stepsArr[i] as Record<string, Object>);
        }
      }
      return;
    } else if (name === 'openKeyboard') {
      this.conversation.openStickerKeyboard();
    } else if (name === 'closeKeyboard') {
      this.conversation.closeStickerKeyboard();
    } else if (name === 'keyboardTapPack') {
      if (kb === null) throw new Error('sticker keyboard is not open');
      kb.onPackSelected(reqStr(event, 'packId'));
    } else if (name === 'keyboardSearch') {
      if (kb === null) throw new Error('sticker keyboard is not open');
      kb.onSearchQueryChanged(reqStr(event, 'query'));
    } else if (name === 'keyboardTapSticker') {
      if (kb === null) throw new Error('sticker keyboard is not open');
      kb.onStickerSendClicked(this.findKeyboardSticker(optStr(event, 'sectionId'), reqStr(event, 'packId'), reqNum(event, 'stickerId')));
    } else if (name === 'keyboardLongPressSticker') {
      if (kb === null) throw new Error('sticker keyboard is not open');
      kb.onStickerLongPressed(this.findKeyboardSticker(optStr(event, 'sectionId'), reqStr(event, 'packId'), reqNum(event, 'stickerId')));
    } else if (name === 'keyboardAddToFavorites') {
      if (kb === null) throw new Error('sticker keyboard is not open');
      kb.onAddStickerToFavoritesClicked(this.findKeyboardSticker(optStr(event, 'sectionId'), reqStr(event, 'packId'), reqNum(event, 'stickerId')));
    } else if (name === 'keyboardRemoveFavorite') {
      if (kb === null) throw new Error('sticker keyboard is not open');
      kb.onRemoveStickerFromFavoritesClicked(this.findKeyboardSticker(optStr(event, 'sectionId'), reqStr(event, 'packId'), reqNum(event, 'stickerId')));
    } else if (name === 'keyboardConfirmRemoveFavorite') {
      if (kb === null) throw new Error('sticker keyboard is not open');
      kb.onRemoveStickerFromFavoritesConfirmed();
    } else if (name === 'keyboardCancelRemoveFavorite') {
      if (kb === null) throw new Error('sticker keyboard is not open');
      kb.onRemoveStickerFromFavoritesCanceled();
    } else if (name === 'keyboardMoveFavoriteToTop') {
      if (kb === null) throw new Error('sticker keyboard is not open');
      kb.onMoveFavoriteToTopClicked(this.findKeyboardSticker(optStr(event, 'sectionId'), reqStr(event, 'packId'), reqNum(event, 'stickerId')));
    } else if (name === 'keyboardRemovePack') {
      if (kb === null) throw new Error('sticker keyboard is not open');
      kb.onRemoveStickerPackClicked(reqStr(event, 'packId'), reqStr(event, 'packKey'));
    } else if (name === 'keyboardConfirmRemovePack') {
      if (kb === null) throw new Error('sticker keyboard is not open');
      kb.onRemoveStickerPackConfirmed();
    } else if (name === 'keyboardCancelRemovePack') {
      if (kb === null) throw new Error('sticker keyboard is not open');
      kb.onRemoveStickerPackCanceled();
    } else if (name === 'keyboardClearRecents') {
      if (kb === null) throw new Error('sticker keyboard is not open');
      kb.onClearRecentStickersClicked();
    } else if (name === 'openStickerPreview') {
      this.conversation.openStickerPreview(
        new StickerLocator(reqStr(event, 'packId'), reqStr(event, 'packKey'), reqNum(event, 'stickerId'), optStr(event, 'emoji'))
      );
    } else if (name === 'previewFavoriteClick') {
      if (sheet === null) throw new Error('sticker preview sheet is not open');
      sheet.onFavoriteClick();
    } else if (name === 'previewRemoveFavoriteConfirm') {
      if (sheet === null) throw new Error('sticker preview sheet is not open');
      sheet.onRemoveFavoriteConfirm();
    } else if (name === 'previewRemoveFavoriteDeny') {
      if (sheet === null) throw new Error('sticker preview sheet is not open');
      sheet.onRemoveFavoriteDeny();
    } else if (name === 'previewDismiss') {
      if (sheet === null) throw new Error('sticker preview sheet is not open');
      sheet.dismissAllowingStateLoss();
    } else if (name === 'openManagement') {
      const act = new StickerManagementActivity();
      act.onCreate();
      this.management = act;
    } else if (name === 'managementResume') {
      if (mgmt === null) throw new Error('sticker management is not open');
      mgmt.onResume();
    } else if (name === 'managementMenuClick') {
      if (mgmt === null) throw new Error('sticker management is not open');
      mgmt.onMenuItemClick(reqStr(event, 'packId'), reqStr(event, 'item'));
    } else if (name === 'managementDialogConfirm') {
      if (mgmt === null) throw new Error('sticker management is not open');
      mgmt.onDialogConfirm();
    } else if (name === 'managementDialogDeny') {
      if (mgmt === null) throw new Error('sticker management is not open');
      mgmt.onDialogDeny();
    } else if (name === 'managementSnackbarAction') {
      if (mgmt === null) throw new Error('sticker management is not open');
      mgmt.onSnackbarAction();
    } else if (name === 'managementSnackbarDismiss') {
      if (mgmt === null) throw new Error('sticker management is not open');
      mgmt.onSnackbarDismissed();
    } else if (name === 'managementToggleSelect') {
      if (mgmt === null) throw new Error('sticker management is not open');
      const pid = reqStr(event, 'packId');
      const st = mgmt.viewModel.uiState;
      const all: StickerPackItem[] = [...st.blessedPacks, ...st.notBlessedPacks, ...st.installedPacks];
      const found = all.find((p: StickerPackItem) => p.id === pid);
      if (found === undefined) throw new Error(`pack ${pid} not found`);
      mgmt.viewModel.toggleSelection(found);
    } else if (name === 'managementRemoveSelected') {
      if (mgmt === null) throw new Error('sticker management is not open');
      mgmt.viewModel.onUninstallStickerPacksRequested(mgmt.viewModel.uiState.selectedPackIds);
    } else if (name === 'closeManagement') {
      if (mgmt === null) throw new Error('sticker management is not open');
      mgmt.onDestroy();
      this.management = null;
    } else if (name === 'advanceClock') {
      this.clock.advance(reqNum(event, 'ms'));
    } else {
      throw new Error(`Unsupported sticker event: ${name}`);
    }
    this.drainAll();
  }

  snapshot(): Record<string, Object | null> {
    const out: Record<string, Object | null> = {};

    if (this.conversation.keyboard === null) {
      out['keyboard'] = null;
    } else {
      const st = this.conversation.keyboard.state;
      const kbObj: Record<string, Object | null> = {};
      kbObj['favoritesEnabled'] = st.favoritesEnabled;
      kbObj['selectedPackId'] = st.selectedPackId;
      kbObj['searchQuery'] = st.searchQuery;
      kbObj['hasNoSearchResults'] = st.hasNoSearchResults;
      kbObj['confirmRemovePack'] = st.confirmRemovePack !== null ? st.confirmRemovePack.packId : null;
      if (st.confirmRemoveFavorite !== null) {
        const cf: Record<string, Object | null> = {};
        cf['packId'] = st.confirmRemoveFavorite.packId;
        cf['stickerId'] = st.confirmRemoveFavorite.stickerId;
        kbObj['confirmRemoveFavorite'] = cf;
      } else {
        kbObj['confirmRemoveFavorite'] = null;
      }
      kbObj['packs'] = st.packs.map((p: KeyboardStickerPack) => {
        const pObj: Record<string, Object | null> = {};
        pObj['id'] = p.id;
        pObj['packKey'] = p.packKey;
        pObj['title'] = p.title;
        pObj['isEmptyFavorites'] = p.isEmptyFavorites;
        pObj['stickerCount'] = p.stickers.length;
        pObj['stickers'] = p.stickers.slice(0, 10).map((s: KeyboardSticker) => {
          const sObj: Record<string, Object | null> = {};
          sObj['packId'] = s.packId;
          sObj['stickerId'] = s.stickerId;
          sObj['emoji'] = s.emoji;
          sObj['isFavorite'] = s.isFavorite;
          return sObj;
        });
        return pObj;
      });
      out['keyboard'] = kbObj;
    }

    if (this.conversation.previewSheet === null) {
      out['preview'] = null;
    } else {
      const sh = this.conversation.previewSheet;
      const pv: Record<string, Object | null> = {};
      pv['isShowing'] = sh.isShowing;
      pv['packId'] = sh.sticker.packId;
      pv['stickerId'] = sh.sticker.stickerId;
      pv['shownFavorite'] = sh.shownFavorite;
      pv['showRemoveFavoriteDialog'] = sh.showRemoveFavoriteDialog;
      out['preview'] = pv;
    }

    if (this.management === null) {
      out['management'] = null;
    } else {
      const act = this.management;
      const st = act.viewModel.uiState;
      const mg: Record<string, Object | null> = {};
      mg['blessedPackIds'] = st.blessedPacks.map((p: StickerPackItem) => p.id);
      mg['notBlessedPackIds'] = st.notBlessedPacks.map((p: StickerPackItem) => p.id);
      mg['installedPackIds'] = st.installedPacks.map((p: StickerPackItem) => p.id);
      mg['multiSelectEnabled'] = st.multiSelectEnabled;
      mg['selectedPackIds'] = st.selectedPackIds.slice().sort();
      const allPacks: StickerPackItem[] = [...st.blessedPacks, ...st.notBlessedPacks];
      mg['packs'] = allPacks.map((p: StickerPackItem) => {
        const item: Record<string, Object | null> = {};
        item['id'] = p.id;
        item['title'] = p.record.title;
        item['isBlessed'] = p.isBlessed;
        item['isInstalled'] = p.isInstalled;
        item['isSelected'] = st.selectedPackIds.includes(p.id);
        item['menuItems'] = act.menuItems(p);
        return item;
      });
      if (act.dialog !== null) {
        const d: Record<string, Object | null> = {};
        d['title'] = act.dialog.title;
        d['body'] = act.dialog.body;
        d['confirm'] = act.dialog.confirm;
        mg['dialog'] = d;
      } else {
        mg['dialog'] = null;
      }
      if (act.snackbar !== null) {
        const sb: Record<string, Object | null> = {};
        sb['message'] = act.snackbar.message;
        sb['actionLabel'] = act.snackbar.actionLabel;
        mg['snackbar'] = sb;
      } else {
        mg['snackbar'] = null;
      }
      out['management'] = mg;
    }

    const db = this.database;
    const blobs = this.blobs;
    const favList: Record<string, Object | null>[] = [];
    if (db !== null && blobs !== null) {
      const stickerRows = db.table('sticker').rows;
      for (const rec of SignalDatabase.stickers.getFavoriteStickers()) {
        const row = stickerRows.find((r: Record<string, Object | null>) => r['_id'] === rec.rowId);
        const fp = row !== undefined && typeof row['file_path'] === 'string' ? (row['file_path'] as string) : null;
        const fObj: Record<string, Object | null> = {};
        fObj['packId'] = rec.packId;
        fObj['stickerId'] = rec.stickerId;
        fObj['emoji'] = rec.emoji;
        fObj['favoritedAt'] = rec.favoritedAt;
        fObj['hasFile'] = blobs.exists(fp);
        favList.push(fObj);
      }
    }
    out['favoriteCount'] = favList.length;
    out['favoriteStickers'] = favList.slice(0, 10);

    const hiddenIds: string[] = [];
    if (db !== null) {
      for (const p of db.table('sticker_pack').rows) {
        if (p['hidden'] === 1 && typeof p['pack_id'] === 'string') {
          hiddenIds.push(p['pack_id'] as string);
        }
      }
    }
    hiddenIds.sort();
    out['hiddenPackIds'] = hiddenIds;
    out['previewStickers'] = this.buildPreviewStickers();

    return out;
  }

  private buildPreviewStickers(): Record<string, Object | null>[] {
    const out: Record<string, Object | null>[] = [];
    const db = this.database;
    if (db === null) {
      return out;
    }
    const seen = new Set<string>();
    const packKeyById = new Map<string, string>();
    for (const row of db.table('sticker_pack').rows) {
      const pid = row['pack_id'];
      const pkey = row['pack_key'];
      if (typeof pid === 'string' && typeof pkey === 'string') {
        packKeyById.set(pid, pkey);
      }
    }
    for (const row of db.table('attachment').rows) {
      const pid = row['sticker_pack_id'];
      const sid = row['sticker_id'];
      if (typeof pid !== 'string' || typeof sid !== 'number') {
        continue;
      }
      const pkey = typeof row['sticker_pack_key'] === 'string' ? (row['sticker_pack_key'] as string) : '';
      const emoji = typeof row['sticker_emoji'] === 'string' ? (row['sticker_emoji'] as string) : '';
      const key = `${pid}:${sid}`;
      if (!seen.has(key)) {
        seen.add(key);
        const obj: Record<string, Object | null> = {};
        obj['packId'] = pid;
        obj['packKey'] = pkey;
        obj['stickerId'] = sid;
        obj['emoji'] = emoji;
        out.push(obj);
      }
    }
    const countPerPack = new Map<string, number>();
    for (const row of db.table('sticker').rows) {
      if (row['cover'] === 1) {
        continue;
      }
      const pid = row['pack_id'];
      const sid = row['sticker_id'];
      if (typeof pid !== 'string' || typeof sid !== 'number') {
        continue;
      }
      const cnt = countPerPack.get(pid) ?? 0;
      if (cnt >= 2) {
        continue;
      }
      const key = `${pid}:${sid}`;
      if (!seen.has(key)) {
        seen.add(key);
        countPerPack.set(pid, cnt + 1);
        const obj: Record<string, Object | null> = {};
        obj['packId'] = pid;
        obj['packKey'] = packKeyById.get(pid) ?? '';
        obj['stickerId'] = sid;
        obj['emoji'] = typeof row['emoji'] === 'string' ? (row['emoji'] as string) : '';
        out.push(obj);
      }
    }
    return out;
  }

  effects(): Record<string, Object | null>[] {
    return this.log.rows;
  }

  invokedMethods(): string[] {
    return this.trace;
  }
}
