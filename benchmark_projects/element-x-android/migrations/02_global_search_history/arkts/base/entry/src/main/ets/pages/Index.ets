import { common } from '@kit.AbilityKit';
import { GlobalSearchOwner } from '../benchmark/GlobalSearchOwner';

class RoomResultRow {
  roomId: string = '';
  name: string = '';
}

class MessageResultRow {
  roomId: string = '';
  eventId: string = '';
  body: string = '';
}

/** Screen entry for Element X base (v26.09.2): renders interactive global search UI without history/backfill. */
@Entry
@Component
struct Index {
  @StorageProp('appManagedByHarness') managedByHarness: boolean = false;
  @StorageProp('appLiveStep') liveStep: string = 'Ready';
  @StorageProp('appLiveSummary') @Watch('onSnapshotChanged') summary: string = '{}';
  @StorageProp('appUiRevision') @Watch('onSnapshotChanged') uiRevision: number = 0;

  @State isEnabled: boolean = false;
  @State isSearchActive: boolean = false;
  @State queryInputText: string = '';
  @State currentTarget: string = 'ROOMS';
  @State resultsStatus: string = 'uninitialized';
  @State resultsType: string = '';
  @State roomResults: RoomResultRow[] = [];
  @State messageResults: MessageResultRow[] = [];

  private owner: GlobalSearchOwner | null = null;
  private suppressTextSync: boolean = false;
  private pendingQueryDispatches: number = 0;

  aboutToAppear(): void {
    const owner = new GlobalSearchOwner(getContext(this) as common.UIAbilityContext);
    this.owner = owner;
    AppStorage.setOrCreate('appScreenOwner', owner);
    if (!this.managedByHarness) {
      const given: Record<string, Object> = {};
      owner.mount(given);
      this.syncFromOwner('preview');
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
      this.isEnabled = snap['isEnabled'] === true;
      this.isSearchActive = snap['isSearchActive'] === true;
      this.currentTarget = typeof snap['target'] === 'string' ? (snap['target'] as string) : 'ROOMS';

      const nextQuery = typeof snap['query'] === 'string' ? (snap['query'] as string) : '';
      if (this.pendingQueryDispatches === 0 && this.queryInputText !== nextQuery) {
        this.suppressTextSync = true;
        this.queryInputText = nextQuery;
        this.suppressTextSync = false;
      }

      const res = snap['results'] as Record<string, Object | null> | null;
      if (res !== null && res !== undefined) {
        this.resultsStatus = typeof res['status'] === 'string' ? (res['status'] as string) : 'uninitialized';
        this.resultsType = typeof res['type'] === 'string' ? (res['type'] as string) : '';

        const rawRooms = Array.isArray(res['roomItems']) ? (res['roomItems'] as Record<string, Object | null>[]) : [];
        const rRows: RoomResultRow[] = [];
        for (let i = 0; i < rawRooms.length; i++) {
          const item = new RoomResultRow();
          item.roomId = String(rawRooms[i]['roomId'] ?? '');
          item.name = String(rawRooms[i]['name'] ?? item.roomId);
          rRows.push(item);
        }
        this.roomResults = rRows;

        const rawMsgs = Array.isArray(res['messageItems']) ? (res['messageItems'] as Record<string, Object | null>[]) : [];
        const mRows: MessageResultRow[] = [];
        for (let i = 0; i < rawMsgs.length; i++) {
          const item = new MessageResultRow();
          item.roomId = String(rawMsgs[i]['roomId'] ?? '');
          item.eventId = String(rawMsgs[i]['eventId'] ?? '');
          item.body = String(rawMsgs[i]['body'] ?? '');
          mRows.push(item);
        }
        this.messageResults = mRows;
      } else {
        this.resultsStatus = 'uninitialized';
        this.resultsType = '';
        this.roomResults = [];
        this.messageResults = [];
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
      Text('Element X search (v26.09.2 base)').fontSize(18).fontWeight(FontWeight.Bold)
      Text(this.liveStep).fontSize(12).fontColor('#3366CC')

      Row({ space: 8 }) {
        Text(`MessageSearch=${this.isEnabled} | Active=${this.isSearchActive}`).fontSize(12).layoutWeight(1)
        Button(this.isSearchActive ? 'Close Search' : 'Open Search')
          .id('search_visibility_toggle')
          .onClick(() => {
            const ev: Record<string, Object> = { 'name': 'toggleSearchVisibility' };
            this.dispatchUi(ev, 'ui: toggleSearchVisibility');
          })
      }.width('100%')

      Scroll() {
        Column({ space: 8 }) {
          if (this.isSearchActive) {
            Row({ space: 6 }) {
              TextInput({ placeholder: 'Search rooms or messages...', text: this.queryInputText })
                .id('search_query_input')
                .layoutWeight(1)
                .onChange((val: string) => {
                  if (this.suppressTextSync || val === this.queryInputText) {
                    return;
                  }
                  this.queryInputText = val;
                  if (this.owner === null) {
                    return;
                  }
                  this.pendingQueryDispatches += 1;
                  const ev: Record<string, Object> = { 'name': 'typeQuery', 'query': val };
                  this.owner.dispatch(ev).then(() => {
                    this.pendingQueryDispatches -= 1;
                    this.syncFromOwner('ui: typeQuery');
                  });
                })
              Button('Clear')
                .id('search_query_clear_btn')
                .onClick(() => {
                  this.suppressTextSync = true;
                  this.queryInputText = '';
                  this.suppressTextSync = false;
                  const ev: Record<string, Object> = { 'name': 'clearQuery' };
                  this.dispatchUi(ev, 'ui: clearQuery');
                })
            }.width('100%')

            Row({ space: 8 }) {
              Button(this.currentTarget === 'ROOMS' ? '[Rooms]' : 'Rooms')
                .id('search_target_ROOMS')
                .layoutWeight(1)
                .onClick(() => {
                  const ev: Record<string, Object> = { 'name': 'selectTarget', 'target': 'ROOMS' };
                  this.dispatchUi(ev, 'ui: selectTarget ROOMS');
                })
              Button(this.currentTarget === 'MESSAGES' ? '[Messages]' : 'Messages')
                .id('search_target_MESSAGES')
                .layoutWeight(1)
                .onClick(() => {
                  const ev: Record<string, Object> = { 'name': 'selectTarget', 'target': 'MESSAGES' };
                  this.dispatchUi(ev, 'ui: selectTarget MESSAGES');
                })
            }.width('100%')

            if (this.resultsStatus === 'loading') {
              Text('Searching...').fontSize(13).width('100%')
            } else if (this.resultsStatus === 'success') {
              Column({ space: 6 }) {
                if (this.resultsType === 'rooms') {
                  Text(`Rooms (${this.roomResults.length})`).fontSize(13).fontWeight(FontWeight.Medium).width('100%')
                  ForEach(this.roomResults, (item: RoomResultRow) => {
                    Button(`${item.name} (${item.roomId})`)
                      .id(`search_room_result_${item.roomId}`)
                      .width('100%')
                      .onClick(() => {
                        const ev: Record<string, Object> = { 'name': 'openRoomResult', 'roomId': item.roomId };
                        this.dispatchUi(ev, `ui: openRoomResult ${item.roomId}`);
                      })
                  }, (item: RoomResultRow) => `${item.roomId}:${item.name}`)
                } else if (this.resultsType === 'messages') {
                  Text(`Messages (${this.messageResults.length})`).fontSize(13).fontWeight(FontWeight.Medium).width('100%')
                  ForEach(this.messageResults, (item: MessageResultRow) => {
                    Text(`${item.eventId}: ${item.body}`).fontSize(12).width('100%')
                  }, (item: MessageResultRow) => `${item.roomId}:${item.eventId}`)
                }
              }.width('100%').padding(10).backgroundColor('#FFF8EC')
            }
          }
        }.width('100%')
      }.align(Alignment.TopStart).layoutWeight(1).width('100%')
    }.width('100%').height('100%').padding(14)
  }
}
