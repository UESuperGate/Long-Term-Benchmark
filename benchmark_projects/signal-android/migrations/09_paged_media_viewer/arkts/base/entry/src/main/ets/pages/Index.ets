import { jsonMap, JsonMap, MediaViewerPageOwner } from '../feature/MediaViewerPageOwner';
import { registerMediaViewerPageOwner } from '../integration/PageOwnerRegistry';

class PagerPageRow {
  index: number = 0;
  id: number = 0;
  isCurrent: boolean = false;
}

@Entry
@Component
struct Index {
  @StorageProp('appManagedByHarness') managedByHarness: boolean = false;
  @StorageProp('appLiveStep') liveStep: string = 'Ready';
  @StorageProp('appLiveSummary') @Watch('onSnapshotChanged') summary: string = '{}';
  @StorageProp('appUiRevision') @Watch('onSnapshotChanged') uiRevision: number = 0;

  @State currentAttachmentId: number = 0;
  @State currentPosition: number = 0;
  @State itemCount: number = 0;
  @State mediaReady: boolean = false;
  @State finished: boolean = false;
  @State isReturningToSharedElement: boolean = false;
  @State pageRows: PagerPageRow[] = [];
  @State status: string = 'Ready';
  @State railAttachmentInput: string = '';
  @State pagerPosInput: string = '';
  @State dragOffsetX: number = 0;
  @State dragOffsetY: number = 0;

  private owner?: MediaViewerPageOwner;
  private lastMountCount: number = 0;
  private touchStartX: number = 0;
  private touchStartY: number = 0;
  private touchLastX: number = 0;
  private touchLastY: number = 0;
  private touchTracking: boolean = false;

  aboutToAppear(): void {
    const owner = MediaViewerPageOwner.create(jsonMap());
    this.owner = owner;
    registerMediaViewerPageOwner(owner);
    if (!this.managedByHarness) {
      this.syncFromOwner('preview');
    } else {
      this.parseSummary(this.summary);
    }
  }

  onSnapshotChanged(): void {
    this.parseSummary(this.summary);
  }

  private syncMountReset(): void {
    if (this.owner === undefined) {
      return;
    }
    const snap = this.owner.currentSnapshot();
    const callsRaw = snap['productionCalls'];
    let mountCount = 0;
    if (Array.isArray(callsRaw)) {
      const calls = callsRaw as Object[];
      for (let i = 0; i < calls.length; i++) {
        if (String(calls[i]) === 'MediaViewerPageOwner.mount') {
          mountCount += 1;
        }
      }
    }
    if (mountCount !== this.lastMountCount) {
      this.lastMountCount = mountCount;
      this.railAttachmentInput = '';
      this.pagerPosInput = '';
      this.dragOffsetX = 0;
      this.dragOffsetY = 0;
      this.touchTracking = false;
    }
  }

  private syncFromOwner(step: string): void {
    if (this.owner === undefined) {
      return;
    }
    const text = JSON.stringify(this.owner.currentSnapshot());
    AppStorage.setOrCreate('appLiveStep', step);
    AppStorage.setOrCreate('appLiveSummary', text);
    AppStorage.setOrCreate('appUiRevision', (AppStorage.get<number>('appUiRevision') ?? 0) + 1);
    this.parseSummary(text);
  }

  private parseSummary(raw: string): void {
    this.syncMountReset();
    if (!raw || raw[0] !== '{') {
      return;
    }
    try {
      const root = JSON.parse(raw) as Record<string, Object | null>;
      const stateObj = (root['state'] as Record<string, Object | null> | null) ?? root;
      const curId = typeof stateObj['currentAttachmentId'] === 'number'
        ? (stateObj['currentAttachmentId'] as number)
        : 0;
      const pos = typeof stateObj['position'] === 'number'
        ? (stateObj['position'] as number)
        : 0;
      this.currentAttachmentId = curId;
      this.currentPosition = pos;
      this.mediaReady = stateObj['mediaReady'] === true;
      this.finished = stateObj['finished'] === true;
      this.isReturningToSharedElement = stateObj['isReturningToSharedElement'] === true;

      const rawItems = Array.isArray(stateObj['items']) ? (stateObj['items'] as Object[]) : [];
      this.itemCount = rawItems.length;
      const rows: PagerPageRow[] = [];
      for (let i = 0; i < rawItems.length; i++) {
        const row = new PagerPageRow();
        row.index = i;
        row.id = Number(rawItems[i]);
        row.isCurrent = i === pos || row.id === curId;
        rows.push(row);
      }
      this.pageRows = rows;
      this.status = JSON.stringify(stateObj);
    } catch (_e) {
    }
  }

  private dispatchUi(event: JsonMap, label: string): void {
    if (this.owner === undefined) {
      return;
    }
    this.owner.dispatch(event);
    this.syncFromOwner(label);
  }

  private handlePagerTouch(event: TouchEvent): void {
    const pt = event.touches.length > 0
      ? event.touches[0]
      : (event.changedTouches.length > 0 ? event.changedTouches[0] : undefined);
    if (pt === undefined) {
      return;
    }
    if (event.type === TouchType.Down) {
      this.touchStartX = pt.x;
      this.touchStartY = pt.y;
      this.touchLastX = pt.x;
      this.touchLastY = pt.y;
      this.touchTracking = true;
    } else if (event.type === TouchType.Move) {
      if (this.touchTracking) {
        this.touchLastX = pt.x;
        this.touchLastY = pt.y;
        this.dragOffsetX = this.touchLastX - this.touchStartX;
        this.dragOffsetY = this.touchLastY - this.touchStartY;
      }
    } else if (event.type === TouchType.Cancel) {
      this.touchTracking = false;
      this.dragOffsetX = 0;
      this.dragOffsetY = 0;
    } else if (event.type === TouchType.Up) {
      if (!this.touchTracking) {
        return;
      }
      this.touchTracking = false;
      const dx = pt.x - this.touchStartX;
      const dy = pt.y - this.touchStartY;
      this.dragOffsetX = 0;
      this.dragOffsetY = 0;
      const slop = 20;
      if (Math.abs(dx) >= slop && Math.abs(dx) >= Math.abs(dy)) {
        const nextPos = dx < 0 ? this.currentPosition + 1 : Math.max(0, this.currentPosition - 1);
        const positions: number[] = [this.currentPosition, nextPos];
        this.dispatchUi(
          jsonMap(['name', 'positions'], ['pageScrolledAndSettled', positions as Object]),
          'ui: pageScrolledAndSettled',
        );
      } else if (Math.abs(dy) >= slop && Math.abs(dy) > Math.abs(dx)) {
        const toShared = dy < 0;
        this.dispatchUi(
          jsonMap(['name', 'toSharedElement'], ['dragDismissed', toShared]),
          'ui: dragDismissed',
        );
      }
    }
  }

  build() {
    Column({ space: 6 }) {
      Row({ space: 8 }) {
        Text('Paged Media Viewer')
          .fontSize(17)
          .fontWeight(FontWeight.Bold)
          .layoutWeight(1)
        Text(this.isReturningToSharedElement ? 'Anchor (returning)' : 'Shared Anchor')
          .id('mv_shared_element_anchor')
          .fontSize(10)
          .padding({ left: 8, right: 8, top: 4, bottom: 4 })
          .backgroundColor('#E8EEF8')
          .borderRadius(6)
      }.width('100%')

      Text(this.liveStep)
        .fontSize(10)
        .fontColor('#3366CC')
        .width('100%')
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })

      Column({ space: 4 }) {
        Column({ space: 4 }) {
          Text(this.itemCount > 0 || this.currentAttachmentId > 0 ? `Media #${this.currentAttachmentId}` : 'No media')
            .fontSize(16)
            .fontWeight(FontWeight.Bold)
          Text(`pos=${this.currentPosition} | count=${this.itemCount} | ready=${this.mediaReady} | finished=${this.finished}`)
            .fontSize(11)
          Text('Swipe left/right to page · Drag down/up to dismiss')
            .fontSize(10)
            .fontColor('#556677')
        }
        .alignItems(HorizontalAlign.Center)
        .translate({ x: this.dragOffsetX * 0.25, y: this.dragOffsetY * 0.25 })
      }
      .id('mv_pager_surface')
      .width('100%')
      .height(140)
      .justifyContent(FlexAlign.Center)
      .backgroundColor('#EEF3FA')
      .borderRadius(10)
      .padding(10)
      .onTouch((event: TouchEvent) => {
        this.handlePagerTouch(event);
      })

      Scroll() {
        Row({ space: 6 }) {
          ForEach(this.pageRows, (row: PagerPageRow) => {
            Button(`${row.index === this.currentPosition ? '* ' : ''}P${row.index} (#${row.id})`)
              .id(`mv_pager_page_${row.index}`)
              .height(30)
              .fontSize(11)
              .padding({ left: 8, right: 8, top: 0, bottom: 0 })
              .onClick(() => {
                this.dispatchUi(
                  jsonMap(['name', 'position'], ['pageSettled', row.index]),
                  `ui: pageSettled ${row.index}`,
                );
              })
          }, (row: PagerPageRow) => `${row.index}:${row.id}`)
        }.id('mv_pager_pages_row')
      }
      .scrollable(ScrollDirection.Horizontal)
      .align(Alignment.TopStart)
      .width('100%')

      Row({ space: 6 }) {
        Text('Page pos:').fontSize(11)
        TextInput({ text: this.pagerPosInput })
          .id('mv_pager_pos_input')
          .type(InputType.Number)
          .height(34)
          .fontSize(12)
          .layoutWeight(1)
          .onChange((val: string) => {
            this.pagerPosInput = val;
          })
        Button('Settle Page')
          .id('mv_pager_settle_btn')
          .height(34)
          .fontSize(11)
          .padding({ left: 10, right: 10, top: 0, bottom: 0 })
          .onClick(() => {
            const trimmed = this.pagerPosInput.trim();
            const parsed = trimmed.length > 0 ? parseInt(trimmed, 10) : this.currentPosition;
            if (Number.isNaN(parsed)) {
              return;
            }
            this.dispatchUi(
              jsonMap(['name', 'position'], ['pageSettled', parsed]),
              `ui: pageSettled ${parsed}`,
            );
          })
      }.width('100%')

      Scroll() {
        Row({ space: 6 }) {
          ForEach(this.pageRows, (row: PagerPageRow) => {
            Button(`${row.id === this.currentAttachmentId ? '* ' : ''}Item #${row.id}`)
              .id(`mv_rail_item_${row.id}`)
              .height(30)
              .fontSize(11)
              .padding({ left: 8, right: 8, top: 0, bottom: 0 })
              .onClick(() => {
                this.dispatchUi(
                  jsonMap(['name', 'attachmentId'], ['railItemClicked', row.id]),
                  `ui: railItemClicked ${row.id}`,
                );
              })
          }, (row: PagerPageRow) => `${row.index}:${row.id}`)
        }.id('mv_album_rail')
      }
      .scrollable(ScrollDirection.Horizontal)
      .align(Alignment.TopStart)
      .width('100%')

      Row({ space: 6 }) {
        Text('Rail ID:').fontSize(11)
        TextInput({ text: this.railAttachmentInput })
          .id('mv_rail_attachment_input')
          .type(InputType.Number)
          .height(34)
          .fontSize(12)
          .layoutWeight(1)
          .onChange((val: string) => {
            this.railAttachmentInput = val;
          })
        Button('Select Rail')
          .id('mv_rail_select_btn')
          .height(34)
          .fontSize(11)
          .padding({ left: 10, right: 10, top: 0, bottom: 0 })
          .onClick(() => {
            const trimmed = this.railAttachmentInput.trim();
            if (trimmed.length === 0) {
              return;
            }
            const parsed = parseInt(trimmed, 10);
            if (Number.isNaN(parsed)) {
              return;
            }
            this.dispatchUi(
              jsonMap(['name', 'attachmentId'], ['railItemClicked', parsed]),
              `ui: railItemClicked ${parsed}`,
            );
          })
      }.width('100%')

      Scroll() {
        Text(this.status)
          .fontSize(11)
          .width('100%')
      }
      .align(Alignment.TopStart)
      .layoutWeight(1)
      .width('100%')
    }
    .width('100%')
    .height('100%')
    .padding({ top: 36, left: 12, right: 12, bottom: 16 })
  }
}
