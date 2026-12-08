import { common } from '@kit.AbilityKit';
import { AppRootOwner } from '../benchmark/AppRootOwner';

class ShareRoomRow {
  roomId: string = '';
  name: string = '';
  selected: boolean = false;
}

/** Screen entry for Element X final (v26.10.1): renders interactive multi-account share UI bound to AppRootOwner. */
@Entry
@Component
struct Index {
  @StorageProp('appManagedByHarness') managedByHarness: boolean = false;
  @StorageProp('appLiveStep') liveStep: string = 'Ready';
  @StorageProp('appLiveSummary') @Watch('onSnapshotChanged') summary: string = '{}';
  @StorageProp('appUiRevision') @Watch('onSnapshotChanged') uiRevision: number = 0;

  @State latestSessionLabel: string = 'none';
  @State routeSummary: string = 'empty';
  @State verifyingSession: string = '';
  @State hasShareFailure: boolean = false;
  @State hasRoomSelect: boolean = false;
  @State selectedAccount: string = '';
  @State showAccountSwitch: boolean = false;
  @State isAccountListExpanded: boolean = false;
  @State otherAccounts: string[] = [];
  @State hasRoomListError: boolean = false;
  @State noResultsFound: boolean = false;
  @State rooms: ShareRoomRow[] = [];
  @State searchQueryText: string = '';

  private owner: AppRootOwner | null = null;
  private suppressTextSync: boolean = false;

  aboutToAppear(): void {
    const owner = new AppRootOwner(getContext(this) as common.UIAbilityContext);
    this.owner = owner;
    AppStorage.setOrCreate('appScreenOwner', owner);
    if (!this.managedByHarness) {
      const given: Record<string, Object> = {};
      owner.mount(given);
      const initialEvent: Record<string, Object> = { 'name': 'appStarted' };
      owner.dispatch(initialEvent).then(() => {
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

  private parseSummary(raw: string): void {
    if (!raw || raw[0] !== '{') {
      return;
    }
    try {
      const snap = JSON.parse(raw) as Record<string, Object | null>;
      const latest = snap['latestSessionId'];
      this.latestSessionLabel = typeof latest === 'string' && latest.length > 0 ? latest : 'none';

      const backstack = Array.isArray(snap['backstack']) ? (snap['backstack'] as Record<string, Object | null>[]) : [];
      const parts: string[] = [];
      let verifying: string = '';
      for (let i = 0; i < backstack.length; i++) {
        const b = backstack[i];
        const tgt = String(b['target'] ?? '');
        let seg = tgt;
        const sid = typeof b['sessionId'] === 'string' ? (b['sessionId'] as string) : '';
        if (sid.length > 0) {
          seg += `(${sid})`;
        }
        if (typeof b['roomId'] === 'string') {
          seg += `[${b['roomId']}]`;
        }
        parts.push(seg);
        if (i === backstack.length - 1 && tgt === 'OtherAccountSessionVerification') {
          verifying = sid;
        }
      }
      this.routeSummary = parts.length > 0 ? parts.join(' -> ') : 'empty';
      this.verifyingSession = verifying;

      const share = snap['share'] as Record<string, Object | null> | null;
      this.hasShareFailure = share !== null && share !== undefined && share['status'] === 'failure';

      const rs = snap['roomSelect'] as Record<string, Object | null> | null;
      if (rs !== null && rs !== undefined) {
        this.hasRoomSelect = true;
        this.selectedAccount = typeof rs['selectedAccount'] === 'string' ? (rs['selectedAccount'] as string) : '';
        this.showAccountSwitch = rs['showAccountSwitch'] === true;
        this.isAccountListExpanded = rs['isAccountListExpanded'] === true;
        this.hasRoomListError = rs['hasRoomListError'] === true;
        this.otherAccounts = Array.isArray(rs['otherAccounts']) ? (rs['otherAccounts'] as string[]).slice() : [];

        const nextQuery = typeof rs['query'] === 'string' ? (rs['query'] as string) : '';
        if (nextQuery.length === 0 && this.searchQueryText.length > 0) {
          this.suppressTextSync = true;
          this.searchQueryText = '';
          this.suppressTextSync = false;
        }

        const selectedArr = Array.isArray(rs['selectedRoomIds']) ? (rs['selectedRoomIds'] as string[]) : [];
        const selectedSet = new Set<string>(selectedArr);
        const resObj = rs['result'] as Record<string, Object | null> | null;
        this.noResultsFound = resObj !== null && resObj !== undefined && resObj['type'] === 'NoResultsFound';

        const rawRooms = Array.isArray(rs['rooms']) ? (rs['rooms'] as Record<string, Object | null>[]) : [];
        const rows: ShareRoomRow[] = [];
        for (let i = 0; i < rawRooms.length; i++) {
          const r = new ShareRoomRow();
          r.roomId = String(rawRooms[i]['roomId'] ?? '');
          r.name = String(rawRooms[i]['name'] ?? r.roomId);
          r.selected = selectedSet.has(r.roomId);
          rows.push(r);
        }
        this.rooms = rows;
      } else {
        this.hasRoomSelect = false;
        this.selectedAccount = '';
        this.showAccountSwitch = false;
        this.isAccountListExpanded = false;
        this.otherAccounts = [];
        this.hasRoomListError = false;
        this.noResultsFound = false;
        this.rooms = [];
        if (this.searchQueryText.length > 0) {
          this.suppressTextSync = true;
          this.searchQueryText = '';
          this.suppressTextSync = false;
        }
      }
    } catch (_e) {
    }
  }

  private dispatchUi(event: Record<string, Object>, label: string): void {
    if (this.owner === null) {
      return;
    }
    this.owner.dispatch(event).then(() => {
      this.syncFromOwner(label);
    });
  }

  build() {
    Column({ space: 8 }) {
      Text('Element X share (v26.10.1)').fontSize(17).fontWeight(FontWeight.Bold)
      Text(this.liveStep).fontSize(11).fontColor('#3366CC')
      Text(`Active: ${this.latestSessionLabel}`).fontSize(13).width('100%')
      Text(`Route: ${this.routeSummary}`)
        .fontSize(12)
        .width('100%')
        .padding(8)
        .backgroundColor('#EEF2F7')

      Scroll() {
        Column({ space: 10 }) {
          if (this.verifyingSession.length > 0) {
            Text(`Verifying session: ${this.verifyingSession}`)
              .fontSize(13)
              .width('100%')
              .padding(10)
              .backgroundColor('#FFF3CD')
          }

          if (this.hasShareFailure) {
            Column({ space: 6 }) {
              Text('Share failed').fontSize(13).fontColor('#B00020').width('100%')
              Button('Dismiss Error')
                .id('share_clear_error_btn')
                .width('100%')
                .onClick(() => {
                  const ev: Record<string, Object> = { 'name': 'shareClearError' };
                  this.dispatchUi(ev, 'ui: shareClearError');
                })
            }.width('100%').padding(10).backgroundColor('#FDECEC')
          }

          if (this.hasRoomSelect) {
            Column({ space: 8 }) {
              if (this.selectedAccount.length > 0) {
                Text(`Account: ${this.selectedAccount}`).fontSize(14).fontWeight(FontWeight.Medium).width('100%')
              }

              if (this.showAccountSwitch) {
                Button(this.isAccountListExpanded ? 'Hide accounts' : 'Switch account')
                  .id('room_select_account_toggle')
                  .width('100%')
                  .onClick(() => {
                    const ev: Record<string, Object> = { 'name': 'roomSelectToggleAccountList' };
                    this.dispatchUi(ev, 'ui: roomSelectToggleAccountList');
                  })

                Column({ space: 6 }) {
                  Text(this.isAccountListExpanded ? 'Other accounts (expanded):' : 'Quick switch:')
                    .fontSize(12)
                    .width('100%')
                  ForEach(this.otherAccounts, (uid: string) => {
                    Button(uid)
                      .id(`room_select_account_row_${uid}`)
                      .width('100%')
                      .onClick(() => {
                        const ev: Record<string, Object> = { 'name': 'roomSelectSelectAccount', 'sessionId': uid };
                        this.dispatchUi(ev, `ui: select ${uid}`);
                      })
                  }, (uid: string) => uid)
                }.width('100%').padding(8).backgroundColor(this.isAccountListExpanded ? '#DCE8FF' : '#EBF1FA')
              }

              Row({ space: 8 }) {
                Button('Cancel')
                  .id('room_select_cancel_btn')
                  .layoutWeight(1)
                  .onClick(() => {
                    const ev: Record<string, Object> = { 'name': 'roomSelectCancel' };
                    this.dispatchUi(ev, 'ui: roomSelectCancel');
                  })
                Button('Confirm')
                  .id('room_select_confirm_btn')
                  .layoutWeight(1)
                  .onClick(() => {
                    const ev: Record<string, Object> = { 'name': 'roomSelectConfirm' };
                    this.dispatchUi(ev, 'ui: roomSelectConfirm');
                  })
              }.width('100%')

              Row({ space: 6 }) {
                TextInput({ placeholder: 'Search rooms...', text: this.searchQueryText })
                  .id('room_select_search_input')
                  .layoutWeight(1)
                  .onChange((val: string) => {
                    this.searchQueryText = val;
                    if (this.suppressTextSync) {
                      return;
                    }
                    const ev: Record<string, Object> = { 'name': 'roomSelectSearch', 'query': val };
                    this.dispatchUi(ev, 'ui: roomSelectSearch');
                  })
                Button('Clear')
                  .id('room_select_search_clear_btn')
                  .onClick(() => {
                    this.suppressTextSync = true;
                    this.searchQueryText = '';
                    this.suppressTextSync = false;
                    const ev: Record<string, Object> = { 'name': 'roomSelectSearch', 'query': '' };
                    this.dispatchUi(ev, 'ui: roomSelectSearch clear');
                  })
              }.width('100%')

              if (this.hasRoomListError) {
                Text(`Error: Could not load rooms for ${this.selectedAccount}`)
                  .fontSize(13)
                  .fontColor('#B00020')
                  .width('100%')
                  .padding(8)
              } else if (this.noResultsFound) {
                Text('No results found').fontSize(13).width('100%').padding(8)
              } else {
                ForEach(this.rooms, (room: ShareRoomRow) => {
                  Button(`${room.selected ? '[x]' : '[ ]'} ${room.name} (${room.roomId})`)
                    .id(`room_select_room_row_${room.roomId}`)
                    .width('100%')
                    .onClick(() => {
                      const ev: Record<string, Object> = { 'name': 'roomSelectToggleRoom', 'roomId': room.roomId };
                      this.dispatchUi(ev, `ui: toggle ${room.roomId}`);
                    })
                }, (room: ShareRoomRow) => `${room.roomId}:${room.selected}`)
              }
            }.width('100%').padding(10).backgroundColor('#F5F8FF')
          }
        }.width('100%')
      }.align(Alignment.TopStart).layoutWeight(1).width('100%')
    }.width('100%').height('100%').padding(12)
  }
}
