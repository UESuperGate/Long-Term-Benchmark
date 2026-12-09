import { common } from '@kit.AbilityKit';
import { CommentsScreenOwner, UiCommentRow } from '../benchmark/CommentsScreenOwner';

class CommentRowUi {
  id: number = 0;
  author: string = '';
  snippet: string = '';
  status: string = '';
  selected: boolean = false;
}

class BatchActionUi {
  action: string = '';
  enabled: boolean = true;
}

class TabItemUi {
  id: string;
  label: string;

  constructor(id: string, label: string) {
    this.id = id;
    this.label = label;
  }
}

const TABS: TabItemUi[] = [
  new TabItemUi('ALL', 'All'),
  new TabItemUi('PENDING', 'Pend'),
  new TabItemUi('APPROVED', 'Appr'),
  new TabItemUi('SPAM', 'Spam'),
  new TabItemUi('TRASHED', 'Trash')
];

function legacyBatchActionsForTab(tab: string): BatchActionUi[] {
  let names: string[];
  if (tab === 'PENDING') {
    names = ['APPROVE', 'SPAM', 'TRASH'];
  } else if (tab === 'APPROVED') {
    names = ['UNAPPROVE', 'SPAM', 'TRASH'];
  } else if (tab === 'SPAM') {
    names = ['NOT_SPAM', 'TRASH'];
  } else if (tab === 'TRASHED') {
    names = ['UNTRASH', 'DELETE'];
  } else {
    names = ['APPROVE', 'UNAPPROVE', 'SPAM', 'TRASH'];
  }
  return names.map((name: string) => {
    const item = new BatchActionUi();
    item.action = name;
    item.enabled = true;
    return item;
  });
}

function chunkBatchActions(items: BatchActionUi[], size: number): BatchActionUi[][] {
  const rows: BatchActionUi[][] = [];
  for (let i = 0; i < items.length; i += size) {
    rows.push(items.slice(i, i + size));
  }
  return rows;
}

/** Screen entry (base 26.9): interactive legacy comments list UI bound to CommentsScreenOwner. */
@Entry
@Component
struct Index {
  @StorageProp('appManagedByHarness') managedByHarness: boolean = false;
  @StorageProp('appLiveStep') liveStep: string = 'Ready';
  @StorageProp('appLiveSummary') @Watch('onSnapshotChanged') summary: string = '{}';
  @StorageProp('appUiRevision') @Watch('onSnapshotChanged') uiRevision: number = 0;

  @State screen: string = '';
  @State currentTab: string = 'ALL';
  @State isLoading: boolean = false;
  @State tabError: string = '';
  @State selectedIds: number[] = [];
  @State batchActionRows: BatchActionUi[][] = [];
  @State pendingAction: string = '';
  @State snackbarMessage: string = '';
  @State snackbarActionLabel: string = '';
  @State commentRows: CommentRowUi[] = [];

  private owner: CommentsScreenOwner | null = null;

  aboutToAppear(): void {
    const owner = new CommentsScreenOwner(getContext(this) as common.UIAbilityContext);
    this.owner = owner;
    AppStorage.setOrCreate('appScreenOwner', owner);
    if (!this.managedByHarness) {
      const given: Record<string, Object> = {};
      owner.mount(given);
      const initialEvent: Record<string, Object> = { 'name': 'openComments' };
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
      this.screen = typeof snap['screen'] === 'string' ? (snap['screen'] as string) : '';
      if (this.owner !== null) {
        this.currentTab = this.owner.uiCurrentTab();
        const sb = this.owner.uiSnackbar();
        this.snackbarMessage = sb !== null ? sb.message : '';
        this.snackbarActionLabel = sb !== null && sb.actionLabel !== null ? sb.actionLabel : '';
      } else {
        this.snackbarMessage = '';
        this.snackbarActionLabel = '';
      }

      const legacy = snap['legacy'] as Record<string, Object | null> | null;
      if (this.screen === 'legacy' && legacy !== null && legacy !== undefined) {
        this.isLoading = legacy['isLoading'] === true;
        this.tabError = typeof legacy['error'] === 'string' ? (legacy['error'] as string) : '';
        const sel = Array.isArray(legacy['selectedIds']) ? (legacy['selectedIds'] as number[]).slice() : [];
        this.selectedIds = sel;
        this.batchActionRows = sel.length > 0 ? chunkBatchActions(legacyBatchActionsForTab(this.currentTab), 3) : [];
        this.pendingAction = typeof legacy['pendingConfirmation'] === 'string'
          ? (legacy['pendingConfirmation'] as string)
          : '';
        this.buildCommentRows(sel);
      } else {
        this.isLoading = false;
        this.tabError = '';
        this.selectedIds = [];
        this.batchActionRows = [];
        this.pendingAction = '';
        this.commentRows = [];
      }
    } catch (_e) {
    }
  }

  private buildCommentRows(selectedIds: number[]): void {
    if (this.owner === null) {
      this.commentRows = [];
      return;
    }
    const rawRows: UiCommentRow[] = this.owner.uiVisibleComments();
    const out: CommentRowUi[] = [];
    for (let i = 0; i < rawRows.length; i++) {
      const src = rawRows[i];
      const row = new CommentRowUi();
      row.id = src.id;
      row.author = src.author;
      row.snippet = src.snippet;
      row.status = src.status;
      row.selected = selectedIds.includes(src.id);
      out.push(row);
    }
    this.commentRows = out;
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
      Text('WordPress comments (26.9 base)').fontSize(16).fontWeight(FontWeight.Bold).width('100%')
      Text(this.liveStep).fontSize(11).fontColor('#3366CC').width('100%')

      Row({ space: 8 }) {
        Button('Open Comments')
          .id('wp_open_comments_btn')
          .height(32)
          .fontSize(11)
          .onClick(() => {
            const ev: Record<string, Object> = { 'name': 'openComments' };
            this.dispatchUi(ev, 'ui: openComments');
          })
        Text(`screen=${this.screen.length > 0 ? this.screen : 'none'} · tab=${this.currentTab}`)
          .fontSize(11)
          .layoutWeight(1)
      }.width('100%')

      if (this.screen === 'legacy') {
        Row({ space: 4 }) {
          ForEach(TABS, (tab: TabItemUi) => {
            Button(this.currentTab === tab.id ? `[${tab.label}]` : tab.label)
              .id(`comments_tab_${tab.id}`)
              .height(30)
              .fontSize(10)
              .padding({ left: 6, right: 6, top: 2, bottom: 2 })
              .layoutWeight(1)
              .onClick(() => {
                const ev: Record<string, Object> = { 'name': 'selectTab', 'tab': tab.id };
                this.dispatchUi(ev, `ui: selectTab ${tab.id}`);
              })
          }, (tab: TabItemUi) => `${tab.id}:${this.currentTab === tab.id}`)
        }.width('100%')

        Row({ space: 6 }) {
          Button('Refresh')
            .id('comments_pull_refresh_btn')
            .height(30)
            .fontSize(11)
            .onClick(() => {
              const ev: Record<string, Object> = { 'name': 'pullToRefresh', 'tab': this.currentTab };
              this.dispatchUi(ev, 'ui: pullToRefresh');
            })
        }.width('100%')

        if (this.selectedIds.length > 0) {
          Column({ space: 4 }) {
            Row({ space: 6 }) {
              Button('Clear')
                .id('comments_clear_selection_btn')
                .height(30)
                .fontSize(11)
                .onClick(() => {
                  const ev: Record<string, Object> = { 'name': 'clearSelection' };
                  this.dispatchUi(ev, 'ui: clearSelection');
                })
              Text(`${this.selectedIds.length} selected`).fontSize(12).layoutWeight(1)
            }.width('100%')

            ForEach(this.batchActionRows, (chunk: BatchActionUi[], idx: number) => {
              Row({ space: 4 }) {
                ForEach(chunk, (item: BatchActionUi) => {
                  Button(item.action)
                    .id(`comments_batch_action_${item.action}`)
                    .height(30)
                    .fontSize(10)
                    .enabled(item.enabled)
                    .layoutWeight(1)
                    .onClick(() => {
                      const ev: Record<string, Object> = {
                        'name': 'batchAction',
                        'action': item.action,
                        'tab': this.currentTab
                      };
                      this.dispatchUi(ev, `ui: batchAction ${item.action}`);
                    })
                }, (item: BatchActionUi) => `${item.action}:${item.enabled}`)
              }.width('100%')
            }, (chunk: BatchActionUi[], idx: number) => `row:${idx}:${chunk.map((x: BatchActionUi) => `${x.action}:${x.enabled}`).join(',')}`)
          }.width('100%').padding(6).backgroundColor('#E8F0FE')
        }

        if (this.pendingAction.length > 0) {
          Row({ space: 6 }) {
            Text(`Confirm ${this.pendingAction}?`).fontSize(12).layoutWeight(1)
            Button('Confirm')
              .id('comments_confirm_pending_btn')
              .height(30)
              .fontSize(11)
              .onClick(() => {
                const ev: Record<string, Object> = { 'name': 'confirmPendingAction', 'tab': this.currentTab };
                this.dispatchUi(ev, 'ui: confirmPendingAction');
              })
            Button('Cancel')
              .id('comments_dismiss_pending_btn')
              .height(30)
              .fontSize(11)
              .onClick(() => {
                const ev: Record<string, Object> = { 'name': 'dismissPendingAction' };
                this.dispatchUi(ev, 'ui: dismissPendingAction');
              })
          }.width('100%').padding(6).backgroundColor('#FFF4E5')
        }
      }

      if (this.snackbarMessage.length > 0) {
        Row({ space: 6 }) {
          Text(this.snackbarMessage).fontSize(11).fontColor('#FFFFFF').layoutWeight(1)
          if (this.snackbarActionLabel.length > 0) {
            Button(this.snackbarActionLabel)
              .id('comments_snackbar_action_btn')
              .height(28)
              .fontSize(11)
              .onClick(() => {
                const ev: Record<string, Object> = { 'name': 'snackbarAction' };
                this.dispatchUi(ev, 'ui: snackbarAction');
              })
          }
        }.width('100%').padding(6).backgroundColor('#323232')
      }

      Scroll() {
        Column({ space: 4 }) {
          if (this.screen === 'legacy') {
            if (this.isLoading) {
              Text('Loading...').fontSize(12).width('100%')
            }
            if (this.tabError.length > 0) {
              Text(`Error: ${this.tabError}`).fontSize(12).fontColor('#B00020').width('100%')
            }
            if (this.commentRows.length === 0) {
              Text('No comments').fontSize(12).fontColor('#666666').width('100%')
            } else {
              ForEach(this.commentRows, (row: CommentRowUi) => {
                Row({ space: 6 }) {
                  Text(`${row.selected ? '[x] ' : ''}#${row.id} ${row.author} (${row.status}): ${row.snippet}`)
                    .fontSize(12)
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                    .layoutWeight(1)
                }
                .width('100%')
                .padding({ left: 10, right: 10, top: 8, bottom: 8 })
                .backgroundColor(row.selected ? '#DCE8FF' : '#F5F7FA')
                .borderRadius(6)
                .id(`comment_row_${row.id}`)
                .onClick(() => {
                  const ev: Record<string, Object> = { 'name': 'tapComment', 'commentId': row.id };
                  this.dispatchUi(ev, `ui: tapComment ${row.id}`);
                })
                .gesture(
                  LongPressGesture({ repeat: false })
                    .onAction(() => {
                      const ev: Record<string, Object> = { 'name': 'longPressComment', 'commentId': row.id };
                      this.dispatchUi(ev, `ui: longPressComment ${row.id}`);
                    })
                )
              }, (row: CommentRowUi) => `${row.id}:${row.selected}:${row.status}:${row.author}:${row.snippet}`)
            }

            Button('Load More')
              .id('comments_load_more_btn')
              .height(32)
              .fontSize(11)
              .width('100%')
              .onClick(() => {
                const ev: Record<string, Object> = { 'name': 'scrollToEnd', 'tab': this.currentTab };
                this.dispatchUi(ev, 'ui: scrollToEnd');
              })
          }
        }.width('100%')
      }.align(Alignment.TopStart).layoutWeight(1).width('100%')
    }.width('100%').height('100%').padding(12)
  }
}
