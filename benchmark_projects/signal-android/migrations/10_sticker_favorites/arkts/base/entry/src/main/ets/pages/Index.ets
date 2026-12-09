import { common } from '@kit.AbilityKit';
import { StickerScreenOwner } from '../benchmark/StickerScreenOwner';

class PreviewStickerRow {
  packId: string = '';
  packKey: string = '';
  stickerId: number = 0;
  emoji: string = '';
  label: string = '';
}

class KbStickerRow {
  sectionId: string = '';
  packId: string = '';
  stickerId: number = 0;
  emoji: string = '';
  isFavorite: boolean = false;
  label: string = '';
}

class KbPackRow {
  id: string = '';
  packKey: string = '';
  title: string = '';
  tabLabel: string = '';
  isEmptyFavorites: boolean = false;
  stickerCount: number = 0;
  stickers: KbStickerRow[] = [];
}

class MgmtMenuBtn {
  item: string = '';
  label: string = '';
}

class MgmtPackRow {
  id: string = '';
  title: string = '';
  isSelected: boolean = false;
  menus: MgmtMenuBtn[] = [];
}

/** Screen entry for Signal stickers (v8.30.3 base): renders interactive sticker controls bound to StickerScreenOwner. */
@Entry
@Component
struct Index {
  @StorageProp('appManagedByHarness') managedByHarness: boolean = false;
  @StorageProp('appLiveStep') liveStep: string = 'Ready';
  @StorageProp('appLiveSummary') @Watch('onSnapshotChanged') summary: string = '{}';
  @StorageProp('appUiRevision') @Watch('onSnapshotChanged') uiRevision: number = 0;

  @State favoriteCount: number = 0;
  @State previewStickers: PreviewStickerRow[] = [];

  @State hasPreview: boolean = false;
  @State previewPackId: string = '';
  @State previewStickerId: number = 0;
  @State previewHasFavControl: boolean = false;
  @State previewIsFav: boolean = false;
  @State previewShowRemoveDialog: boolean = false;

  @State hasManagement: boolean = false;
  @State mgmtMultiSelect: boolean = false;
  @State mgmtDialogTitle: string = '';
  @State mgmtDialogBody: string = '';
  @State mgmtDialogConfirm: string = '';
  @State mgmtSnackbarMsg: string = '';
  @State mgmtSnackbarAction: string = '';
  @State mgmtPacks: MgmtPackRow[] = [];

  @State hasKeyboard: boolean = false;
  @State kbFavoritesEnabled: boolean = false;
  @State kbSelectedPackId: string = '';
  @State kbHasNoSearchResults: boolean = false;
  @State kbConfirmRemovePack: string = '';
  @State kbConfirmRemoveFavPack: string = '';
  @State kbConfirmRemoveFavSticker: number = 0;
  @State kbPacks: KbPackRow[] = [];
  @State searchQueryInput: string = '';

  private owner: StickerScreenOwner | null = null;
  private suppressTextSync: boolean = false;
  private pendingSearchDispatches: number = 0;
  private lastLongPressAt: number = 0;

  aboutToAppear(): void {
    const owner = new StickerScreenOwner(getContext(this) as common.UIAbilityContext);
    this.owner = owner;
    AppStorage.setOrCreate('appScreenOwner', owner);
    if (!this.managedByHarness) {
      const given: Record<string, Object> = {};
      owner.mount(given);
      const initialEv: Record<string, Object> = { 'name': 'openKeyboard' };
      owner.dispatch(initialEv).then(() => {
        this.syncFromOwner('preview');
      });
    } else {
      this.parseSummary(this.summary);
    }
  }

  onSnapshotChanged(): void {
    this.parseSummary(this.summary);
  }

  private syncFromOwner(step: string): void {
    if (this.owner === null) {
      return;
    }
    const text = JSON.stringify(this.owner.snapshot());
    AppStorage.setOrCreate('appLiveStep', step);
    AppStorage.setOrCreate('appLiveSummary', text);
    AppStorage.setOrCreate('appUiRevision', (AppStorage.get<number>('appUiRevision') ?? 0) + 1);
    this.parseSummary(text);
  }

  private dispatchUi(event: Record<string, Object>, label: string): void {
    if (this.owner === null) {
      return;
    }
    this.owner.dispatch(event).then(() => {
      this.syncFromOwner(label);
    });
  }

  private parseSummary(raw: string): void {
    if (!raw || raw[0] !== '{') {
      return;
    }
    try {
      const snap = JSON.parse(raw) as Record<string, Object | null>;
      this.favoriteCount = typeof snap['favoriteCount'] === 'number' ? (snap['favoriteCount'] as number) : 0;

      const rawPrevStickers = Array.isArray(snap['previewStickers'])
        ? (snap['previewStickers'] as Record<string, Object | null>[])
        : [];
      const psRows: PreviewStickerRow[] = [];
      for (let i = 0; i < rawPrevStickers.length; i++) {
        const ps = rawPrevStickers[i];
        const row = new PreviewStickerRow();
        row.packId = String(ps['packId'] ?? '');
        row.packKey = String(ps['packKey'] ?? '');
        row.stickerId = Number(ps['stickerId'] ?? 0);
        row.emoji = typeof ps['emoji'] === 'string' ? (ps['emoji'] as string) : '';
        const shortPid = row.packId.length > 10 ? row.packId.substring(0, 10) : row.packId;
        row.label = `Prev ${row.emoji.length > 0 ? row.emoji + ' ' : ''}#${row.stickerId} (${shortPid})`;
        psRows.push(row);
      }
      this.previewStickers = psRows;

      const pv = snap['preview'] as Record<string, Object | null> | null;
      if (pv !== null && pv !== undefined && pv['isShowing'] === true) {
        this.hasPreview = true;
        this.previewPackId = String(pv['packId'] ?? '');
        this.previewStickerId = Number(pv['stickerId'] ?? 0);
        if (typeof pv['shownFavorite'] === 'boolean') {
          this.previewHasFavControl = true;
          this.previewIsFav = pv['shownFavorite'] === true;
        } else {
          this.previewHasFavControl = false;
          this.previewIsFav = false;
        }
        this.previewShowRemoveDialog = pv['showRemoveFavoriteDialog'] === true;
      } else {
        this.hasPreview = false;
        this.previewHasFavControl = false;
        this.previewShowRemoveDialog = false;
      }

      const mg = snap['management'] as Record<string, Object | null> | null;
      if (mg !== null && mg !== undefined) {
        this.hasManagement = true;
        this.mgmtMultiSelect = mg['multiSelectEnabled'] === true;
        const dlg = mg['dialog'] as Record<string, Object | null> | null;
        if (dlg !== null && dlg !== undefined) {
          this.mgmtDialogTitle = String(dlg['title'] ?? '');
          this.mgmtDialogBody = String(dlg['body'] ?? '');
          this.mgmtDialogConfirm = String(dlg['confirm'] ?? 'Confirm');
        } else {
          this.mgmtDialogTitle = '';
          this.mgmtDialogBody = '';
          this.mgmtDialogConfirm = '';
        }
        const sb = mg['snackbar'] as Record<string, Object | null> | null;
        if (sb !== null && sb !== undefined) {
          this.mgmtSnackbarMsg = String(sb['message'] ?? '');
          this.mgmtSnackbarAction = typeof sb['actionLabel'] === 'string' ? (sb['actionLabel'] as string) : '';
        } else {
          this.mgmtSnackbarMsg = '';
          this.mgmtSnackbarAction = '';
        }
        const rawMgmtPacks = Array.isArray(mg['packs'])
          ? (mg['packs'] as Record<string, Object | null>[])
          : [];
        const mRows: MgmtPackRow[] = [];
        for (let i = 0; i < rawMgmtPacks.length; i++) {
          const mp = rawMgmtPacks[i];
          const row = new MgmtPackRow();
          row.id = String(mp['id'] ?? '');
          const t = typeof mp['title'] === 'string' && (mp['title'] as string).length > 0
            ? (mp['title'] as string)
            : row.id;
          row.title = t;
          row.isSelected = mp['isSelected'] === true;
          const items = Array.isArray(mp['menuItems']) ? (mp['menuItems'] as string[]) : [];
          const btns: MgmtMenuBtn[] = [];
          for (let j = 0; j < items.length; j++) {
            const it = items[j];
            if (it === 'StickerManagement_menu_hide_pack') {
              const mb = new MgmtMenuBtn();
              mb.item = it;
              mb.label = 'Hide';
              btns.push(mb);
            } else if (it === 'StickerManagement_menu_remove_pack') {
              const mb = new MgmtMenuBtn();
              mb.item = it;
              mb.label = 'Remove';
              btns.push(mb);
            }
          }
          row.menus = btns;
          mRows.push(row);
        }
        this.mgmtPacks = mRows;
      } else {
        this.hasManagement = false;
        this.mgmtPacks = [];
        this.mgmtDialogTitle = '';
        this.mgmtSnackbarMsg = '';
      }

      const kb = snap['keyboard'] as Record<string, Object | null> | null;
      if (kb !== null && kb !== undefined) {
        this.hasKeyboard = true;
        this.kbFavoritesEnabled = kb['favoritesEnabled'] === true;
        this.kbSelectedPackId = typeof kb['selectedPackId'] === 'string' ? (kb['selectedPackId'] as string) : '';
        this.kbHasNoSearchResults = kb['hasNoSearchResults'] === true;
        this.kbConfirmRemovePack = typeof kb['confirmRemovePack'] === 'string' ? (kb['confirmRemovePack'] as string) : '';

        const crf = kb['confirmRemoveFavorite'] as Record<string, Object | null> | null;
        if (crf !== null && crf !== undefined) {
          this.kbConfirmRemoveFavPack = String(crf['packId'] ?? '');
          this.kbConfirmRemoveFavSticker = Number(crf['stickerId'] ?? 0);
        } else {
          this.kbConfirmRemoveFavPack = '';
          this.kbConfirmRemoveFavSticker = 0;
        }

        const nextQuery = typeof kb['searchQuery'] === 'string' ? (kb['searchQuery'] as string) : '';
        if (this.pendingSearchDispatches === 0 && nextQuery !== this.searchQueryInput) {
          this.suppressTextSync = true;
          this.searchQueryInput = nextQuery;
          this.suppressTextSync = false;
        }

        const rawPacks = Array.isArray(kb['packs']) ? (kb['packs'] as Record<string, Object | null>[]) : [];
        const kRows: KbPackRow[] = [];
        for (let i = 0; i < rawPacks.length; i++) {
          const kp = rawPacks[i];
          const pRow = new KbPackRow();
          pRow.id = String(kp['id'] ?? '');
          pRow.packKey = typeof kp['packKey'] === 'string' ? (kp['packKey'] as string) : '';
          pRow.title = typeof kp['title'] === 'string' && (kp['title'] as string).length > 0
            ? (kp['title'] as string)
            : pRow.id;
          const shortTitle = pRow.title.length > 14 ? pRow.title.substring(0, 14) : pRow.title;
          pRow.tabLabel = (pRow.id === this.kbSelectedPackId ? '*' : '') + shortTitle;
          pRow.isEmptyFavorites = kp['isEmptyFavorites'] === true;
          pRow.stickerCount = Number(kp['stickerCount'] ?? 0);

          const rawStickers = Array.isArray(kp['stickers']) ? (kp['stickers'] as Record<string, Object | null>[]) : [];
          const sRows: KbStickerRow[] = [];
          for (let j = 0; j < rawStickers.length; j++) {
            const ks = rawStickers[j];
            const sRow = new KbStickerRow();
            sRow.sectionId = pRow.id;
            sRow.packId = String(ks['packId'] ?? '');
            sRow.stickerId = Number(ks['stickerId'] ?? 0);
            sRow.emoji = typeof ks['emoji'] === 'string' ? (ks['emoji'] as string) : '';
            sRow.isFavorite = ks['isFavorite'] === true;
            sRow.label = `${sRow.emoji.length > 0 ? sRow.emoji + ' ' : ''}#${sRow.stickerId}`;
            sRows.push(sRow);
          }
          pRow.stickers = sRows;
          kRows.push(pRow);
        }
        this.kbPacks = kRows;
      } else {
        this.hasKeyboard = false;
        this.kbPacks = [];
        this.kbConfirmRemovePack = '';
        this.kbConfirmRemoveFavPack = '';
      }
    } catch (_e) {
    }
  }

  build() {
    Column({ space: 6 }) {
      Text('Signal stickers (v8.30.3 base)').fontSize(15).fontWeight(FontWeight.Bold)
      Text(this.liveStep).fontSize(10).fontColor('#3366CC')

      Row({ space: 6 }) {
        Button('Open Keyboard')
          .id('conv_open_keyboard_btn')
          .height(28)
          .fontSize(11)
          .padding({ left: 8, right: 8, top: 0, bottom: 0 })
          .onClick(() => {
            const ev: Record<string, Object> = { 'name': 'openKeyboard' };
            this.dispatchUi(ev, 'ui: openKeyboard');
          })
        Button('Manage Stickers')
          .id('conv_open_management_btn')
          .height(28)
          .fontSize(11)
          .padding({ left: 8, right: 8, top: 0, bottom: 0 })
          .onClick(() => {
            const ev: Record<string, Object> = { 'name': 'openManagement' };
            this.dispatchUi(ev, 'ui: openManagement');
          })
        Text(`Favs: ${this.favoriteCount}`).fontSize(11)
      }.width('100%')

      if (this.previewStickers.length > 0) {
        Flex({ wrap: FlexWrap.Wrap, alignItems: ItemAlign.Start }) {
          ForEach(this.previewStickers, (ps: PreviewStickerRow) => {
            Button(ps.label)
              .id(`conv_preview_sticker_${ps.packId}_${ps.stickerId}`)
              .height(26)
              .fontSize(10)
              .padding({ left: 6, right: 6, top: 0, bottom: 0 })
              .margin({ right: 4, bottom: 4 })
              .onClick(() => {
                const ev: Record<string, Object> = {
                  'name': 'openStickerPreview',
                  'packId': ps.packId,
                  'packKey': ps.packKey,
                  'stickerId': ps.stickerId,
                  'emoji': ps.emoji,
                };
                this.dispatchUi(ev, `ui: openStickerPreview ${ps.packId}/${ps.stickerId}`);
              })
          }, (ps: PreviewStickerRow) => `${ps.packId}:${ps.stickerId}`)
        }.width('100%')
      }

      Scroll() {
        Column({ space: 6 }) {
          if (this.hasPreview) {
            Column({ space: 4 }) {
              Text(`Sticker Preview: ${this.previewPackId} #${this.previewStickerId}`).fontSize(12).fontWeight(FontWeight.Medium)
              Row({ space: 6 }) {
                if (this.previewHasFavControl) {
                  Button(this.previewIsFav ? 'Remove Favorite' : 'Add Favorite')
                    .id('preview_favorite_btn')
                    .height(28)
                    .fontSize(11)
                    .padding({ left: 8, right: 8, top: 0, bottom: 0 })
                    .onClick(() => {
                      const ev: Record<string, Object> = { 'name': 'previewFavoriteClick' };
                      this.dispatchUi(ev, 'ui: previewFavoriteClick');
                    })
                }
                Button('Dismiss')
                  .id('preview_dismiss_btn')
                  .height(28)
                  .fontSize(11)
                  .padding({ left: 8, right: 8, top: 0, bottom: 0 })
                  .onClick(() => {
                    const ev: Record<string, Object> = { 'name': 'previewDismiss' };
                    this.dispatchUi(ev, 'ui: previewDismiss');
                  })
              }.width('100%')

              if (this.previewShowRemoveDialog) {
                Column({ space: 4 }) {
                  Text('Remove from favorites?').fontSize(11)
                  Row({ space: 6 }) {
                    Button('Remove')
                      .id('preview_remove_fav_confirm_btn')
                      .height(28)
                      .fontSize(11)
                      .onClick(() => {
                        const ev: Record<string, Object> = { 'name': 'previewRemoveFavoriteConfirm' };
                        this.dispatchUi(ev, 'ui: previewRemoveFavoriteConfirm');
                      })
                    Button('Cancel')
                      .id('preview_remove_fav_deny_btn')
                      .height(28)
                      .fontSize(11)
                      .onClick(() => {
                        const ev: Record<string, Object> = { 'name': 'previewRemoveFavoriteDeny' };
                        this.dispatchUi(ev, 'ui: previewRemoveFavoriteDeny');
                      })
                  }
                }.width('100%').padding(6).backgroundColor('#FFE8E8')
              }
            }.width('100%').padding(8).backgroundColor('#EEF4FF')
          }

          if (this.hasManagement) {
            Column({ space: 4 }) {
              Row({ space: 6 }) {
                Text('Sticker Management').fontSize(12).fontWeight(FontWeight.Medium).layoutWeight(1)
                if (this.mgmtMultiSelect) {
                  Button('Remove Selected')
                    .id('mgmt_remove_selected_btn')
                    .height(28)
                    .fontSize(11)
                    .padding({ left: 8, right: 8, top: 0, bottom: 0 })
                    .onClick(() => {
                      const ev: Record<string, Object> = { 'name': 'managementRemoveSelected' };
                      this.dispatchUi(ev, 'ui: managementRemoveSelected');
                    })
                }
              }.width('100%')

              if (this.mgmtDialogTitle.length > 0) {
                Column({ space: 4 }) {
                  Text(`${this.mgmtDialogTitle}: ${this.mgmtDialogBody}`).fontSize(11).width('100%')
                  Row({ space: 6 }) {
                    Button(this.mgmtDialogConfirm)
                      .id('mgmt_dialog_confirm_btn')
                      .height(28)
                      .fontSize(11)
                      .onClick(() => {
                        const ev: Record<string, Object> = { 'name': 'managementDialogConfirm' };
                        this.dispatchUi(ev, 'ui: managementDialogConfirm');
                      })
                    Button('Cancel')
                      .id('mgmt_dialog_deny_btn')
                      .height(28)
                      .fontSize(11)
                      .onClick(() => {
                        const ev: Record<string, Object> = { 'name': 'managementDialogDeny' };
                        this.dispatchUi(ev, 'ui: managementDialogDeny');
                      })
                  }
                }.width('100%').padding(6).backgroundColor('#FFE8E8')
              }

              if (this.mgmtSnackbarMsg.length > 0) {
                Row({ space: 6 }) {
                  Text(this.mgmtSnackbarMsg).fontSize(11).layoutWeight(1)
                  if (this.mgmtSnackbarAction.length > 0) {
                    Button(this.mgmtSnackbarAction)
                      .id('mgmt_snackbar_action_btn')
                      .height(26)
                      .fontSize(10)
                      .padding({ left: 6, right: 6, top: 0, bottom: 0 })
                      .onClick(() => {
                        const ev: Record<string, Object> = { 'name': 'managementSnackbarAction' };
                        this.dispatchUi(ev, 'ui: managementSnackbarAction');
                      })
                  }
                  Button('Dismiss')
                    .id('mgmt_snackbar_dismiss_btn')
                    .height(26)
                    .fontSize(10)
                    .padding({ left: 6, right: 6, top: 0, bottom: 0 })
                    .onClick(() => {
                      const ev: Record<string, Object> = { 'name': 'managementSnackbarDismiss' };
                      this.dispatchUi(ev, 'ui: managementSnackbarDismiss');
                    })
                }.width('100%').padding(6).backgroundColor('#E3F2FD')
              }

              ForEach(this.mgmtPacks, (mp: MgmtPackRow) => {
                Row({ space: 4 }) {
                  Button(`${mp.isSelected ? '[x]' : '[ ]'} ${mp.title}`)
                    .id(`mgmt_pack_select_${mp.id}`)
                    .height(28)
                    .fontSize(11)
                    .padding({ left: 6, right: 6, top: 0, bottom: 0 })
                    .onClick(() => {
                      const ev: Record<string, Object> = { 'name': 'managementToggleSelect', 'packId': mp.id };
                      this.dispatchUi(ev, `ui: managementToggleSelect ${mp.id}`);
                    })
                  ForEach(mp.menus, (mb: MgmtMenuBtn) => {
                    Button(mb.label)
                      .id(`mgmt_menu_${mp.id}_${mb.item}`)
                      .height(28)
                      .fontSize(11)
                      .padding({ left: 6, right: 6, top: 0, bottom: 0 })
                      .onClick(() => {
                        const ev: Record<string, Object> = {
                          'name': 'managementMenuClick',
                          'packId': mp.id,
                          'item': mb.item,
                        };
                        this.dispatchUi(ev, `ui: managementMenuClick ${mp.id}/${mb.label}`);
                      })
                  }, (mb: MgmtMenuBtn) => `${mp.id}:${mb.item}`)
                }.width('100%')
              }, (mp: MgmtPackRow) => `${mp.id}:${mp.isSelected}:${mp.menus.length}`)
            }.width('100%').padding(8).backgroundColor('#FFF8EE')
          }

          if (this.hasKeyboard) {
            Column({ space: 4 }) {
              Row({ space: 6 }) {
                TextInput({ placeholder: 'Search stickers...', text: this.searchQueryInput })
                  .id('kb_search_input')
                  .height(34)
                  .fontSize(12)
                  .layoutWeight(1)
                  .onChange((val: string) => {
                    if (this.suppressTextSync || val === this.searchQueryInput) {
                      return;
                    }
                    this.searchQueryInput = val;
                    if (this.owner === null) {
                      return;
                    }
                    this.pendingSearchDispatches += 1;
                    const ev: Record<string, Object> = { 'name': 'keyboardSearch', 'query': val };
                    this.owner.dispatch(ev).then(() => {
                      this.pendingSearchDispatches -= 1;
                      this.syncFromOwner('ui: keyboardSearch');
                    });
                  })
                Button('Clear')
                  .id('kb_search_clear_btn')
                  .height(30)
                  .fontSize(11)
                  .padding({ left: 8, right: 8, top: 0, bottom: 0 })
                  .onClick(() => {
                    this.suppressTextSync = true;
                    this.searchQueryInput = '';
                    this.suppressTextSync = false;
                    const ev: Record<string, Object> = { 'name': 'keyboardSearch', 'query': '' };
                    this.dispatchUi(ev, 'ui: keyboardSearch clear');
                  })
              }.width('100%')

              if (this.kbConfirmRemovePack.length > 0) {
                Row({ space: 6 }) {
                  Text(`Remove ${this.kbConfirmRemovePack}?`).fontSize(11).layoutWeight(1)
                  Button('Confirm')
                    .id('kb_confirm_remove_pack_btn')
                    .height(28)
                    .fontSize(11)
                    .onClick(() => {
                      const ev: Record<string, Object> = { 'name': 'keyboardConfirmRemovePack' };
                      this.dispatchUi(ev, 'ui: keyboardConfirmRemovePack');
                    })
                  Button('Cancel')
                    .id('kb_cancel_remove_pack_btn')
                    .height(28)
                    .fontSize(11)
                    .onClick(() => {
                      const ev: Record<string, Object> = { 'name': 'keyboardCancelRemovePack' };
                      this.dispatchUi(ev, 'ui: keyboardCancelRemovePack');
                    })
                }.width('100%').padding(6).backgroundColor('#FFE8E8')
              }

              if (this.kbConfirmRemoveFavPack.length > 0) {
                Row({ space: 6 }) {
                  Text(`Unfav #${this.kbConfirmRemoveFavSticker}?`).fontSize(11).layoutWeight(1)
                  Button('Confirm')
                    .id('kb_confirm_remove_fav_btn')
                    .height(28)
                    .fontSize(11)
                    .onClick(() => {
                      const ev: Record<string, Object> = { 'name': 'keyboardConfirmRemoveFavorite' };
                      this.dispatchUi(ev, 'ui: keyboardConfirmRemoveFavorite');
                    })
                  Button('Cancel')
                    .id('kb_cancel_remove_fav_btn')
                    .height(28)
                    .fontSize(11)
                    .onClick(() => {
                      const ev: Record<string, Object> = { 'name': 'keyboardCancelRemoveFavorite' };
                      this.dispatchUi(ev, 'ui: keyboardCancelRemoveFavorite');
                    })
                }.width('100%').padding(6).backgroundColor('#FFE8E8')
              }

              if (this.kbHasNoSearchResults) {
                Text('No search results').fontSize(11).width('100%')
              }

              Flex({ wrap: FlexWrap.Wrap, alignItems: ItemAlign.Start }) {
                ForEach(this.kbPacks, (kp: KbPackRow) => {
                  Button(kp.tabLabel)
                    .id(`kb_pack_tab_${kp.id}`)
                    .height(26)
                    .fontSize(10)
                    .padding({ left: 6, right: 6, top: 0, bottom: 0 })
                    .margin({ right: 4, bottom: 4 })
                    .onClick(() => {
                      const ev: Record<string, Object> = { 'name': 'keyboardTapPack', 'packId': kp.id };
                      this.dispatchUi(ev, `ui: keyboardTapPack ${kp.id}`);
                    })
                }, (kp: KbPackRow) => `${kp.id}:${kp.tabLabel}`)
              }.width('100%')

              ForEach(this.kbPacks, (kp: KbPackRow) => {
                Column({ space: 2 }) {
                  Row({ space: 6 }) {
                    Text(`${kp.title} (${kp.stickerCount})`).fontSize(11).fontWeight(FontWeight.Medium).layoutWeight(1)
                    if (kp.id === 'media-keyboard-recents') {
                      Button('Clear Recents')
                        .id('kb_clear_recents_btn')
                        .height(26)
                        .fontSize(10)
                        .padding({ left: 6, right: 6, top: 0, bottom: 0 })
                        .onClick(() => {
                          const ev: Record<string, Object> = { 'name': 'keyboardClearRecents' };
                          this.dispatchUi(ev, 'ui: keyboardClearRecents');
                        })
                    }
                    if (kp.packKey.length > 0) {
                      Button('Remove Pack')
                        .id(`kb_pack_remove_${kp.id}`)
                        .height(26)
                        .fontSize(10)
                        .padding({ left: 6, right: 6, top: 0, bottom: 0 })
                        .onClick(() => {
                          const ev: Record<string, Object> = {
                            'name': 'keyboardRemovePack',
                            'packId': kp.id,
                            'packKey': kp.packKey,
                          };
                          this.dispatchUi(ev, `ui: keyboardRemovePack ${kp.id}`);
                        })
                    }
                  }.width('100%')

                  ForEach(kp.stickers, (s: KbStickerRow) => {
                    Row({ space: 4 }) {
                      Button(s.label)
                        .id(`kb_sticker_${s.packId}_${s.stickerId}`)
                        .height(26)
                        .fontSize(10)
                        .padding({ left: 6, right: 6, top: 0, bottom: 0 })
                        .onClick(() => {
                          if (Date.now() - this.lastLongPressAt < 600) {
                            return;
                          }
                          const ev: Record<string, Object> = {
                            'name': 'keyboardTapSticker',
                            'sectionId': s.sectionId,
                            'packId': s.packId,
                            'stickerId': s.stickerId,
                          };
                          this.dispatchUi(ev, `ui: keyboardTapSticker ${s.packId}/${s.stickerId}`);
                        })
                        .gesture(
                          LongPressGesture({ repeat: false, duration: 500 })
                            .onAction(() => {
                              this.lastLongPressAt = Date.now();
                              const ev: Record<string, Object> = {
                                'name': 'keyboardLongPressSticker',
                                'sectionId': s.sectionId,
                                'packId': s.packId,
                                'stickerId': s.stickerId,
                              };
                              this.dispatchUi(ev, `ui: keyboardLongPressSticker ${s.packId}/${s.stickerId}`);
                            })
                        )

                      if (this.kbFavoritesEnabled) {
                        if (!s.isFavorite) {
                          Button('+Fav')
                            .id(`kb_sticker_add_fav_${s.sectionId}_${s.packId}_${s.stickerId}`)
                            .height(26)
                            .fontSize(10)
                            .padding({ left: 6, right: 6, top: 0, bottom: 0 })
                            .onClick(() => {
                              const ev: Record<string, Object> = {
                                'name': 'keyboardAddToFavorites',
                                'sectionId': s.sectionId,
                                'packId': s.packId,
                                'stickerId': s.stickerId,
                              };
                              this.dispatchUi(ev, `ui: keyboardAddToFavorites ${s.packId}/${s.stickerId}`);
                            })
                        } else {
                          if (s.sectionId === 'media-keyboard-favorites') {
                            Button('Top')
                              .id(`kb_sticker_move_top_${s.sectionId}_${s.packId}_${s.stickerId}`)
                              .height(26)
                              .fontSize(10)
                              .padding({ left: 6, right: 6, top: 0, bottom: 0 })
                              .onClick(() => {
                                const ev: Record<string, Object> = {
                                  'name': 'keyboardMoveFavoriteToTop',
                                  'sectionId': s.sectionId,
                                  'packId': s.packId,
                                  'stickerId': s.stickerId,
                                };
                                this.dispatchUi(ev, `ui: keyboardMoveFavoriteToTop ${s.packId}/${s.stickerId}`);
                              })
                          }
                          Button('-Fav')
                            .id(`kb_sticker_rem_fav_${s.sectionId}_${s.packId}_${s.stickerId}`)
                            .height(26)
                            .fontSize(10)
                            .padding({ left: 6, right: 6, top: 0, bottom: 0 })
                            .onClick(() => {
                              const ev: Record<string, Object> = {
                                'name': 'keyboardRemoveFavorite',
                                'sectionId': s.sectionId,
                                'packId': s.packId,
                                'stickerId': s.stickerId,
                              };
                              this.dispatchUi(ev, `ui: keyboardRemoveFavorite ${s.packId}/${s.stickerId}`);
                            })
                        }
                      }
                    }.width('100%')
                  }, (s: KbStickerRow) => `${s.sectionId}:${s.packId}:${s.stickerId}:${s.isFavorite}`)
                }.width('100%')
              }, (kp: KbPackRow) => `${kp.id}:${kp.isEmptyFavorites}:${kp.stickerCount}:${kp.stickers.length}`)
            }.width('100%').padding(8).backgroundColor('#F5F7FA')
          }
        }.width('100%')
      }.align(Alignment.TopStart).layoutWeight(1).width('100%')
    }.width('100%').height('100%').padding(10)
  }
}
