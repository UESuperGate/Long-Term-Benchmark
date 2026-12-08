import { common } from '@kit.AbilityKit';
import { ForwardFeatureOwner } from '../benchmark/ForwardFeatureOwner';

class TimelineRowItem {
  identifier: string = '';
  eventId: string = '';
  canBeForwarded: boolean = false;
  selected: boolean = false;
  label: string = '';
}

class RoomRowItem {
  roomId: string = '';
  label: string = '';
  selected: boolean = false;
}

/** Screen entry for Element X final (v26.10.1): renders interactive timeline selection & forward UI controls. */
@Entry
@Component
struct Index {
  @StorageProp('appManagedByHarness') managedByHarness: boolean = false;
  @StorageProp('appLiveStep') liveStep: string = 'Ready';
  @StorageProp('appLiveSummary') @Watch('onSnapshotChanged') summary: string = '{}';
  @StorageProp('appUiRevision') @Watch('onSnapshotChanged') uiRevision: number = 0;

  @State screen: string = 'messages';
  @State currentRoomId: string = '';
  @State selectionActive: boolean = false;
  @State selectedCount: number = 0;
  @State timelineItems: TimelineRowItem[] = [];
  @State forwardEventCount: number = 0;
  @State selectedRoomIds: string[] = [];
  @State canSelectMoreRooms: boolean = true;
  @State suggestionRooms: RoomRowItem[] = [];
  @State resultType: string = 'Initial';
  @State resultRooms: RoomRowItem[] = [];
  @State forwardErrorRooms: string[] = [];
  @State searchQueryText: string = '';

  private owner: ForwardFeatureOwner | null = null;
  private suppressTextSync: boolean = false;
  private lastSearchQuery: string = '';

  aboutToAppear(): void {
    const owner = new ForwardFeatureOwner(getContext(this) as common.UIAbilityContext);
    this.owner = owner;
    AppStorage.setOrCreate('appScreenOwner', owner);
    if (!this.managedByHarness) {
      const given: Record<string, Object> = { 'currentRoomId': '!room:example.org' };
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

  private buildRoomRows(roomIds: string[], selectedIds: string[], roomNames: Record<string, Object | null>): RoomRowItem[] {
    const rows: RoomRowItem[] = [];
    for (let i = 0; i < roomIds.length; i++) {
      const rid = roomIds[i];
      const nm = typeof roomNames[rid] === 'string' ? (roomNames[rid] as string) : rid;
      const isSel = selectedIds.includes(rid);
      const item = new RoomRowItem();
      item.roomId = rid;
      item.selected = isSel;
      item.label = `${isSel ? '[x]' : '[ ]'} ${nm} (${rid})`;
      rows.push(item);
    }
    return rows;
  }

  private parseSummary(raw: string): void {
    if (!raw || raw[0] !== '{') {
      return;
    }
    try {
      const snap = JSON.parse(raw) as Record<string, Object | null>;
      this.screen = typeof snap['screen'] === 'string' ? (snap['screen'] as string) : 'messages';
      this.currentRoomId = typeof snap['currentRoomId'] === 'string' ? (snap['currentRoomId'] as string) : '';

      const timeline = snap['timeline'] as Record<string, Object | null> | null;
      const selection = timeline !== null && timeline !== undefined
        ? (timeline['selection'] as Record<string, Object | null> | null)
        : null;
      this.selectionActive = selection !== null && selection !== undefined && selection['mode'] === 'active';
      const selectedEventIds = selection !== null && selection !== undefined && Array.isArray(selection['selectedEventIds'])
        ? (selection['selectedEventIds'] as string[])
        : [];
      this.selectedCount = timeline !== null && timeline !== undefined && typeof timeline['selectedCount'] === 'number'
        ? (timeline['selectedCount'] as number)
        : selectedEventIds.length;

      const rawItems = timeline !== null && timeline !== undefined && Array.isArray(timeline['items'])
        ? (timeline['items'] as Record<string, Object | null>[])
        : [];
      const tRows: TimelineRowItem[] = [];
      for (let i = 0; i < rawItems.length; i++) {
        const rawItem = rawItems[i];
        const row = new TimelineRowItem();
        row.identifier = String(rawItem['identifier'] ?? `${i}`);
        row.eventId = typeof rawItem['eventId'] === 'string' ? (rawItem['eventId'] as string) : '';
        row.canBeForwarded = rawItem['canBeForwarded'] === true;
        row.selected = row.eventId.length > 0 && selectedEventIds.includes(row.eventId);
        row.label = String(rawItem['label'] ?? row.identifier);
        tRows.push(row);
      }
      this.timelineItems = tRows;

      const forward = snap['forward'] as Record<string, Object | null> | null;
      if (this.screen === 'forward' && forward !== null && forward !== undefined) {
        const evIds = Array.isArray(forward['eventIds']) ? (forward['eventIds'] as string[]) : [];
        this.forwardEventCount = evIds.length;

        const rs = (forward['roomSelect'] as Record<string, Object | null> | null) ?? {};
        const selRooms = Array.isArray(rs['selectedRoomIds']) ? (rs['selectedRoomIds'] as string[]) : [];
        this.selectedRoomIds = selRooms.slice();
        this.canSelectMoreRooms = rs['canSelectMoreRooms'] !== false;
        const nextQuery = typeof rs['query'] === 'string' ? (rs['query'] as string) : '';
        this.lastSearchQuery = nextQuery;
        if (this.searchQueryText !== nextQuery) {
          this.suppressTextSync = true;
          this.searchQueryText = nextQuery;
          this.suppressTextSync = false;
        }

        const roomNames = (rs['roomNames'] as Record<string, Object | null> | null) ?? {};
        const sugRoomIds = Array.isArray(rs['suggestionRoomIds']) ? (rs['suggestionRoomIds'] as string[]) : [];
        this.suggestionRooms = this.buildRoomRows(sugRoomIds, selRooms, roomNames);

        const res = (rs['result'] as Record<string, Object | null> | null) ?? {};
        this.resultType = typeof res['type'] === 'string' ? (res['type'] as string) : 'Initial';
        const resRoomIds = Array.isArray(res['roomIds']) ? (res['roomIds'] as string[]) : [];
        this.resultRooms = this.buildRoomRows(resRoomIds, selRooms, roomNames);

        const action = (forward['action'] as Record<string, Object | null> | null) ?? {};
        if (action['status'] === 'failure' && Array.isArray(action['failedRoomIds'])) {
          this.forwardErrorRooms = (action['failedRoomIds'] as string[]).slice();
        } else {
          this.forwardErrorRooms = [];
        }
      } else {
        this.forwardEventCount = 0;
        this.selectedRoomIds = [];
        this.suggestionRooms = [];
        this.resultRooms = [];
        this.forwardErrorRooms = [];
        this.lastSearchQuery = '';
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
    Column({ space: 6 }) {
      Text('Element X forward (v26.10.1)').fontSize(17).fontWeight(FontWeight.Bold)
      Text(this.liveStep).fontSize(11).fontColor('#3366CC')
      Text(`Room: ${this.currentRoomId} · screen=${this.screen}`).fontSize(11).width('100%')

      Scroll() {
        Column({ space: 4 }) {
          if (this.screen === 'forward') {
            Row({ space: 6 }) {
              Button('Cancel')
                .id('room_select_cancel_btn')
                .height(34)
                .fontSize(12)
                .onClick(() => {
                  const ev: Record<string, Object> = { 'name': 'roomSelectCancel' };
                  this.dispatchUi(ev, 'ui: roomSelectCancel');
                })
              Text(`Forward (${this.forwardEventCount})`).fontSize(12).layoutWeight(1)
              Button(`Send (${this.selectedRoomIds.length})`)
                .id('room_select_confirm_btn')
                .height(34)
                .fontSize(12)
                .enabled(this.selectedRoomIds.length > 0)
                .onClick(() => {
                  const ev: Record<string, Object> = { 'name': 'roomSelectConfirm' };
                  this.dispatchUi(ev, 'ui: roomSelectConfirm');
                })
            }.width('100%')

            Row({ space: 6 }) {
              TextInput({ placeholder: 'Search rooms...', text: this.searchQueryText })
                .id('room_select_search_input')
                .layoutWeight(1)
                .height(38)
                .onChange((val: string) => {
                  this.searchQueryText = val;
                  if (this.suppressTextSync || val === this.lastSearchQuery) {
                    return;
                  }
                  this.lastSearchQuery = val;
                  const ev: Record<string, Object> = { 'name': 'roomSelectSearch', 'query': val };
                  this.dispatchUi(ev, 'ui: roomSelectSearch');
                })
              Button('Clear')
                .id('room_select_search_clear_btn')
                .height(34)
                .fontSize(12)
                .onClick(() => {
                  this.suppressTextSync = true;
                  this.searchQueryText = '';
                  this.suppressTextSync = false;
                  this.lastSearchQuery = '';
                  const ev: Record<string, Object> = { 'name': 'roomSelectSearch', 'query': '' };
                  this.dispatchUi(ev, 'ui: roomSelectSearch clear');
                })
            }.width('100%')

            if (this.forwardErrorRooms.length > 0) {
              Row({ space: 6 }) {
                Text(`Forward failed: ${this.forwardErrorRooms.join(', ')}`)
                  .fontSize(12)
                  .fontColor('#B00020')
                  .layoutWeight(1)
                Button('OK')
                  .id('forward_error_clear_btn')
                  .height(34)
                  .fontSize(12)
                  .onClick(() => {
                    const ev: Record<string, Object> = { 'name': 'clearForwardError' };
                    this.dispatchUi(ev, 'ui: clearForwardError');
                  })
              }.width('100%').padding(6).backgroundColor('#FFEBEE')
            }

            if (this.suggestionRooms.length > 0) {
              Text('Suggestions').fontSize(12).fontWeight(FontWeight.Medium).width('100%')
              ForEach(this.suggestionRooms, (room: RoomRowItem) => {
                Button(room.label)
                  .id(`room_select_row_${room.roomId}`)
                  .width('100%')
                  .height(36)
                  .fontSize(12)
                  .enabled(room.selected || this.canSelectMoreRooms)
                  .onClick(() => {
                    const ev: Record<string, Object> = { 'name': 'roomSelectToggleRoom', 'roomId': room.roomId };
                    this.dispatchUi(ev, `ui: roomSelectToggleRoom ${room.roomId}`);
                  })
              }, (room: RoomRowItem) => `sug:${room.roomId}:${room.label}:${room.selected}:${this.canSelectMoreRooms}`)
            }

            if (this.resultType === 'NoResultsFound') {
              Text('No results found').fontSize(12).fontColor('#666666').width('100%')
            } else if (this.resultRooms.length > 0) {
              Text('Rooms').fontSize(12).fontWeight(FontWeight.Medium).width('100%')
              ForEach(this.resultRooms, (room: RoomRowItem) => {
                Button(room.label)
                  .id(`room_select_row_${room.roomId}`)
                  .width('100%')
                  .height(36)
                  .fontSize(12)
                  .enabled(room.selected || this.canSelectMoreRooms)
                  .onClick(() => {
                    const ev: Record<string, Object> = { 'name': 'roomSelectToggleRoom', 'roomId': room.roomId };
                    this.dispatchUi(ev, `ui: roomSelectToggleRoom ${room.roomId}`);
                  })
              }, (room: RoomRowItem) => `res:${room.roomId}:${room.label}:${room.selected}:${this.canSelectMoreRooms}`)
            }
          } else {
            if (this.selectionActive) {
              Row({ space: 6 }) {
                Button('Close')
                  .id('selection_exit_btn')
                  .height(34)
                  .fontSize(12)
                  .onClick(() => {
                    const ev: Record<string, Object> = { 'name': 'exitSelectionMode' };
                    this.dispatchUi(ev, 'ui: exitSelectionMode');
                  })
                Text(`${this.selectedCount} selected`).fontSize(12).fontWeight(FontWeight.Medium).layoutWeight(1)
                Button(`Forward (${this.selectedCount})`)
                  .id('selection_confirm_btn')
                  .height(34)
                  .fontSize(12)
                  .enabled(this.selectedCount > 0)
                  .onClick(() => {
                    const ev: Record<string, Object> = { 'name': 'confirmSelectionAction' };
                    this.dispatchUi(ev, 'ui: confirmSelectionAction');
                  })
              }.width('100%').padding(6).backgroundColor('#E8F0FE')
            }

            ForEach(this.timelineItems, (item: TimelineRowItem) => {
              if (this.selectionActive && item.canBeForwarded && item.eventId.length > 0) {
                Button(`${item.selected ? '[x]' : '[ ]'} ${item.label} (${item.eventId})`)
                  .id(`timeline_message_${item.eventId}`)
                  .width('100%')
                  .height(34)
                  .fontSize(12)
                  .onClick(() => {
                    const ev: Record<string, Object> = { 'name': 'toggleSelection', 'eventId': item.eventId };
                    this.dispatchUi(ev, `ui: toggleSelection ${item.eventId}`);
                  })
              } else if (!this.selectionActive && item.canBeForwarded && item.eventId.length > 0) {
                Row({ space: 6 }) {
                  Text(`${item.label} (${item.eventId})`).fontSize(12).layoutWeight(1)
                  Button('Forward')
                    .id(`message_action_forward_${item.eventId}`)
                    .height(34)
                    .fontSize(12)
                    .onClick(() => {
                      const ev: Record<string, Object> = { 'name': 'messageActionForward', 'eventId': item.eventId };
                      this.dispatchUi(ev, `ui: messageActionForward ${item.eventId}`);
                    })
                }.width('100%').padding(4).backgroundColor('#F5F7FA')
              } else {
                Text(item.label).fontSize(11).fontColor('#666666').width('100%').padding(3)
              }
            }, (item: TimelineRowItem) => `${item.identifier}:${this.selectionActive}:${item.selected}:${item.label}:${item.canBeForwarded}`)
          }
        }.width('100%')
      }.align(Alignment.TopStart).layoutWeight(1).width('100%')
    }.width('100%').height('100%').padding(12)
  }
}
