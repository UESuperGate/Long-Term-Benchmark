import { common } from '@kit.AbilityKit';
import { PostsScreenOwner } from '../benchmark/PostsScreenOwner';

class PostRowItem {
  remoteId: number = 0;
  label: string = '';
  quickActions: string[] = [];
  key: string = '';
}

class TabDef {
  key: string = '';
  shortLabel: string = '';

  constructor(key: string, shortLabel: string) {
    this.key = key;
    this.shortLabel = shortLabel;
  }
}

const TAB_DEFS: TabDef[] = [
  new TabDef('PUBLISHED', 'Pub'),
  new TabDef('DRAFTS', 'Drafts'),
  new TabDef('SCHEDULED', 'Sched'),
  new TabDef('TRASHED', 'Trash')
];

/** Screen entry for WordPress final (27.7): interactive Posts screen controls bound to PostsScreenOwner. */
@Entry
@Component
struct Index {
  @StorageProp('appManagedByHarness') managedByHarness: boolean = false;
  @StorageProp('appLiveStep') liveStep: string = 'Ready';
  @StorageProp('appLiveSummary') @Watch('onSnapshotChanged') summary: string = '{}';
  @StorageProp('appUiRevision') @Watch('onSnapshotChanged') uiRevision: number = 0;

  @State screenKind: string = '';
  @State densityLabel: string = 'none';
  @State authorFilter: string = 'EVERYONE';
  @State isAuthorFilterSupported: boolean = false;
  @State isSearchActive: boolean = false;
  @State isOpeningPost: boolean = false;
  @State pendingType: string = '';
  @State pendingPostId: number = 0;
  @State hasPending: boolean = false;
  @State snackbarMessage: string = '';
  @State snackbarActionLabel: string = '';
  @State hasSnackbar: boolean = false;
  @State tabStatusLine: string = '';
  @State postRows: PostRowItem[] = [];
  @State activeTab: string = 'PUBLISHED';
  @State searchTab: string = 'PUBLISHED';
  @State searchText: string = '';

  private owner: PostsScreenOwner | null = null;
  private suppressTextSync: boolean = false;

  aboutToAppear(): void {
    const owner = new PostsScreenOwner(getContext(this) as common.UIAbilityContext);
    this.owner = owner;
    AppStorage.setOrCreate('appScreenOwner', owner);
    if (!this.managedByHarness) {
      const given: Record<string, Object> = {};
      owner.mount(given);
      const initialEvent: Record<string, Object> = { 'name': 'openPosts' };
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

  private currentDisplayTab(): string {
    return this.isSearchActive ? this.searchTab : this.activeTab;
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
      this.screenKind = typeof snap['screen'] === 'string' ? (snap['screen'] as string) : '';

      const sb = snap['lastSnackbar'] as Record<string, Object | null> | null;
      if (sb !== null && sb !== undefined && typeof sb['message'] === 'string') {
        this.hasSnackbar = true;
        this.snackbarMessage = sb['message'] as string;
        this.snackbarActionLabel = typeof sb['actionLabel'] === 'string' ? (sb['actionLabel'] as string) : '';
      } else {
        this.hasSnackbar = false;
        this.snackbarMessage = '';
        this.snackbarActionLabel = '';
      }

      const rs = snap['rs'] as Record<string, Object | null> | null;
      const legacy = snap['legacy'] as Record<string, Object | null> | null;
      if (this.screenKind === 'rs' && rs !== null && rs !== undefined) {
        this.densityLabel = typeof rs['density'] === 'string' ? (rs['density'] as string) : 'none';
        this.authorFilter = typeof rs['authorFilter'] === 'string' ? (rs['authorFilter'] as string) : 'EVERYONE';
        this.isAuthorFilterSupported = rs['isAuthorFilterSupported'] === true;
        this.isSearchActive = rs['isSearchActive'] === true;
        this.isOpeningPost = rs['isOpeningPost'] === true;

        const nextQuery = typeof rs['searchQuery'] === 'string' ? (rs['searchQuery'] as string) : '';
        if ((!this.isSearchActive || nextQuery.length === 0) && this.searchText.length > 0) {
          this.suppressTextSync = true;
          this.searchText = '';
          this.suppressTextSync = false;
        }

        const pending = rs['pendingConfirmation'] as Record<string, Object | null> | null;
        if (pending !== null && pending !== undefined) {
          this.hasPending = true;
          this.pendingType = String(pending['type'] ?? '');
          this.pendingPostId = Number(pending['postId'] ?? 0);
        } else {
          this.hasPending = false;
          this.pendingType = '';
          this.pendingPostId = 0;
        }

        const dispTab = this.currentDisplayTab();
        const tabsObj = (rs['tabs'] as Record<string, Object | null> | null) ?? {};
        const tabState = tabsObj[dispTab] as Record<string, Object | null> | null;
        if (tabState !== null && tabState !== undefined) {
          const errStr = typeof tabState['error'] === 'string' ? ` err=${tabState['error'] as string}` : '';
          this.tabStatusLine = `${dispTab}: loading=${tabState['isLoading'] === true} refreshing=${tabState['isRefreshing'] === true} more=${tabState['canLoadMore'] === true}${errStr}`;
          const rawItems = Array.isArray(tabState['items'])
            ? (tabState['items'] as Record<string, Object | null>[])
            : [];
          const rows: PostRowItem[] = [];
          for (let i = 0; i < rawItems.length; i++) {
            const it = rawItems[i];
            const r = new PostRowItem();
            r.remoteId = Number(it['remoteId'] ?? 0);
            const title = typeof it['title'] === 'string' && (it['title'] as string).length > 0
              ? (it['title'] as string)
              : `#${r.remoteId}`;
            const author = typeof it['authorDisplayName'] === 'string'
              ? ` · ${it['authorDisplayName'] as string}`
              : '';
            const statusLbl = typeof it['statusLabel'] === 'string'
              ? ` [${it['statusLabel'] as string}]`
              : '';
            let metrics = '';
            if (it['areMetricsPending'] === true) {
              metrics = ' · metrics...';
            } else if (it['viewCount'] !== null || it['commentCount'] !== null) {
              const vStr = typeof it['viewCount'] === 'number' ? String(it['viewCount']) : '-';
              const cStr = typeof it['commentCount'] === 'number' ? String(it['commentCount']) : '-';
              metrics = ` · V:${vStr} C:${cStr}`;
            }
            r.label = `${title} (#${r.remoteId})${statusLbl}${author}${metrics}`;
            r.quickActions = Array.isArray(it['quickActions']) ? (it['quickActions'] as string[]).slice() : [];
            r.key = `${r.remoteId}:${r.label}:${r.quickActions.join(',')}`;
            rows.push(r);
          }
          this.postRows = rows;
        } else {
          this.tabStatusLine = `${dispTab}: uninitialized`;
          this.postRows = [];
        }
      } else if (this.screenKind === 'legacy' && legacy !== null && legacy !== undefined) {
        this.isSearchActive = false;
        this.isOpeningPost = false;
        this.hasPending = false;
        this.tabStatusLine = `Legacy: loading=${legacy['isLoading'] === true} hasMore=${legacy['hasMore'] === true}`;
        const ids = Array.isArray(legacy['postIds']) ? (legacy['postIds'] as number[]) : [];
        const rows: PostRowItem[] = [];
        for (let i = 0; i < ids.length; i++) {
          const r = new PostRowItem();
          r.remoteId = ids[i];
          r.label = `Legacy Post #${r.remoteId}`;
          r.key = `${r.remoteId}:${r.label}`;
          rows.push(r);
        }
        this.postRows = rows;
      } else {
        this.isSearchActive = false;
        this.isOpeningPost = false;
        this.hasPending = false;
        this.tabStatusLine = '';
        this.postRows = [];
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
      Text('WordPress Posts (27.7 final)').fontSize(16).fontWeight(FontWeight.Bold)
      Text(this.liveStep).fontSize(11).fontColor('#3366CC')
      Row({ space: 6 }) {
        Button('Open Posts')
          .id('wp_open_posts')
          .height(32)
          .fontSize(11)
          .onClick(() => {
            this.activeTab = 'PUBLISHED';
            this.searchTab = 'PUBLISHED';
            const ev: Record<string, Object> = { 'name': 'openPosts' };
            this.dispatchUi(ev, 'ui: openPosts');
          })
        Text(`screen=${this.screenKind.length > 0 ? this.screenKind : 'none'} | ${this.densityLabel} | ${this.authorFilter}`)
          .fontSize(10)
          .layoutWeight(1)
        if (this.screenKind === 'rs') {
          Button('+ New')
            .id('create_post_btn')
            .height(32)
            .fontSize(11)
            .onClick(() => {
              const ev: Record<string, Object> = { 'name': 'createNewPost' };
              this.dispatchUi(ev, 'ui: createNewPost');
            })
        }
      }.width('100%')

      Scroll() {
        Column({ space: 6 }) {
          if (this.screenKind.length > 0) {
            Row({ space: 4 }) {
              ForEach(TAB_DEFS, (td: TabDef) => {
                Button(`${this.currentDisplayTab() === td.key ? '*' : ''}${td.shortLabel}`)
                  .id(`tab_${td.key}`)
                  .layoutWeight(1)
                  .height(30)
                  .fontSize(10)
                  .padding({ left: 4, right: 4 })
                  .onClick(() => {
                    this.activeTab = td.key;
                    const ev: Record<string, Object> = { 'name': 'selectTab', 'tab': td.key };
                    this.dispatchUi(ev, `ui: selectTab ${td.key}`);
                  })
              }, (td: TabDef) => td.key)
            }.width('100%')

            Row({ space: 4 }) {
              ForEach(TAB_DEFS, (td: TabDef) => {
                Button(`↻ ${td.shortLabel}`)
                  .id(`refresh_tab_${td.key}`)
                  .layoutWeight(1)
                  .height(28)
                  .fontSize(10)
                  .padding({ left: 4, right: 4 })
                  .onClick(() => {
                    const ev: Record<string, Object> = { 'name': 'pullToRefresh', 'tab': td.key };
                    this.dispatchUi(ev, `ui: pullToRefresh ${td.key}`);
                  })
              }, (td: TabDef) => `refresh_${td.key}`)
            }.width('100%')
          }

          if (this.hasSnackbar) {
            Row({ space: 6 }) {
              Text(this.snackbarMessage).fontSize(11).fontColor('#FFFFFF').layoutWeight(1)
              if (this.snackbarActionLabel.length > 0) {
                Button(this.snackbarActionLabel)
                  .id('snackbar_action_btn')
                  .height(28)
                  .fontSize(10)
                  .onClick(() => {
                    const ev: Record<string, Object> = { 'name': 'snackbarAction' };
                    this.dispatchUi(ev, 'ui: snackbarAction');
                  })
              }
            }.width('100%').padding(6).backgroundColor('#323232')
          }

          if (this.screenKind === 'rs') {
            Row({ space: 4 }) {
              if (!this.isSearchActive) {
                Button('Search')
                  .id('search_open_btn')
                  .height(30)
                  .fontSize(11)
                  .onClick(() => {
                    this.searchTab = this.activeTab;
                    const ev: Record<string, Object> = { 'name': 'openSearch' };
                    this.dispatchUi(ev, 'ui: openSearch');
                  })
              }
              Button('Density')
                .id('density_toggle_btn')
                .height(30)
                .fontSize(11)
                .onClick(() => {
                  const ev: Record<string, Object> = { 'name': 'toggleDensity', 'tab': this.currentDisplayTab() };
                  this.dispatchUi(ev, 'ui: toggleDensity');
                })
              if (this.isAuthorFilterSupported) {
                Button(this.authorFilter === 'EVERYONE' ? '*All' : 'All')
                  .id('author_filter_EVERYONE')
                  .height(30)
                  .fontSize(11)
                  .onClick(() => {
                    const ev: Record<string, Object> = {
                      'name': 'selectAuthorFilter',
                      'selection': 'EVERYONE',
                      'tab': this.currentDisplayTab()
                    };
                    this.dispatchUi(ev, 'ui: authorFilter EVERYONE');
                  })
                Button(this.authorFilter === 'ME' ? '*Me' : 'Me')
                  .id('author_filter_ME')
                  .height(30)
                  .fontSize(11)
                  .onClick(() => {
                    const ev: Record<string, Object> = {
                      'name': 'selectAuthorFilter',
                      'selection': 'ME',
                      'tab': this.currentDisplayTab()
                    };
                    this.dispatchUi(ev, 'ui: authorFilter ME');
                  })
              }
            }.width('100%')

            if (this.isSearchActive) {
              Column({ space: 4 }) {
                Row({ space: 4 }) {
                  ForEach(TAB_DEFS, (td: TabDef) => {
                    Button(`${this.searchTab === td.key ? '*' : ''}${td.shortLabel}`)
                      .id(`search_tab_${td.key}`)
                      .layoutWeight(1)
                      .height(28)
                      .fontSize(10)
                      .padding({ left: 2, right: 2 })
                      .onClick(() => {
                        this.searchTab = td.key;
                        this.syncFromOwner(`ui: searchScope ${td.key}`);
                      })
                  }, (td: TabDef) => `scope_${td.key}`)
                }.width('100%')

                TextInput({ placeholder: 'Search posts...', text: this.searchText })
                  .id('search_input')
                  .width('100%')
                  .onChange((val: string) => {
                    this.searchText = val;
                    if (this.suppressTextSync) {
                      return;
                    }
                    const ev: Record<string, Object> = {
                      'name': 'typeSearch',
                      'query': val,
                      'tab': this.searchTab
                    };
                    this.dispatchUi(ev, 'ui: typeSearch');
                  })

                Row({ space: 6 }) {
                  Button('Clear')
                    .id('search_clear_btn')
                    .height(28)
                    .fontSize(10)
                    .onClick(() => {
                      this.suppressTextSync = true;
                      this.searchText = '';
                      this.suppressTextSync = false;
                      const ev: Record<string, Object> = {
                        'name': 'typeSearch',
                        'query': '',
                        'tab': this.searchTab
                      };
                      this.dispatchUi(ev, 'ui: clearSearch');
                    })
                  Button('Close')
                    .id('search_close_btn')
                    .height(28)
                    .fontSize(10)
                    .onClick(() => {
                      this.suppressTextSync = true;
                      this.searchText = '';
                      this.suppressTextSync = false;
                      const ev: Record<string, Object> = {
                        'name': 'closeSearch',
                        'tab': this.searchTab
                      };
                      this.dispatchUi(ev, 'ui: closeSearch');
                    })
                }.width('100%')
              }.width('100%').padding(6).backgroundColor('#EEF4FF')
            }

            if (this.isOpeningPost) {
              Row({ space: 8 }) {
                Text('Opening post...').fontSize(12).layoutWeight(1)
                Button('Cancel')
                  .id('cancel_opening_post_btn')
                  .height(30)
                  .fontSize(11)
                  .onClick(() => {
                    const ev: Record<string, Object> = { 'name': 'cancelOpeningPost' };
                    this.dispatchUi(ev, 'ui: cancelOpeningPost');
                  })
              }.width('100%').padding(6).backgroundColor('#FFF3CD')
            }

            if (this.hasPending) {
              Column({ space: 4 }) {
                Text(`Confirm ${this.pendingType} for post #${this.pendingPostId}?`).fontSize(12).width('100%')
                Row({ space: 6 }) {
                  Button('Dismiss')
                    .id('dismiss_pending_action_btn')
                    .layoutWeight(1)
                    .height(30)
                    .fontSize(11)
                    .onClick(() => {
                      const ev: Record<string, Object> = { 'name': 'dismissPendingAction' };
                      this.dispatchUi(ev, 'ui: dismissPendingAction');
                    })
                  Button('Confirm')
                    .id('confirm_pending_action_btn')
                    .layoutWeight(1)
                    .height(30)
                    .fontSize(11)
                    .onClick(() => {
                      const ev: Record<string, Object> = { 'name': 'confirmPendingAction' };
                      this.dispatchUi(ev, 'ui: confirmPendingAction');
                    })
                }.width('100%')
              }.width('100%').padding(6).backgroundColor('#FDECEA')
            }

            Text(this.tabStatusLine).fontSize(10).width('100%')
            ForEach(this.postRows, (row: PostRowItem) => {
              Column({ space: 2 }) {
                Button(row.label)
                  .id(`post_row_${row.remoteId}`)
                  .width('100%')
                  .fontSize(11)
                  .onClick(() => {
                    const ev: Record<string, Object> = {
                      'name': 'openPost',
                      'postId': row.remoteId,
                      'tab': this.currentDisplayTab()
                    };
                    this.dispatchUi(ev, `ui: openPost ${row.remoteId}`);
                  })
                if (row.quickActions.length > 0) {
                  Row({ space: 4 }) {
                    ForEach(row.quickActions, (qa: string) => {
                      Button(qa)
                        .id(`post_quick_${row.remoteId}_${qa}`)
                        .height(26)
                        .fontSize(10)
                        .onClick(() => {
                          if (qa === 'EDIT') {
                            const ev: Record<string, Object> = {
                              'name': 'openPost',
                              'postId': row.remoteId,
                              'tab': this.currentDisplayTab()
                            };
                            this.dispatchUi(ev, `ui: quickEdit ${row.remoteId}`);
                          } else {
                            const ev: Record<string, Object> = {
                              'name': 'postMenuAction',
                              'postId': row.remoteId,
                              'action': qa
                            };
                            this.dispatchUi(ev, `ui: quick ${qa} ${row.remoteId}`);
                          }
                        })
                    }, (qa: string) => `${row.remoteId}_${qa}`)
                  }.width('100%')
                }
              }.width('100%')
            }, (row: PostRowItem) => row.key)

          } else if (this.screenKind === 'legacy') {
            Text(this.tabStatusLine).fontSize(10).width('100%')
            ForEach(this.postRows, (row: PostRowItem) => {
              Button(row.label)
                .id(`post_row_${row.remoteId}`)
                .width('100%')
                .fontSize(11)
                .onClick(() => {
                  const ev: Record<string, Object> = {
                    'name': 'openPost',
                    'postId': row.remoteId,
                    'tab': this.activeTab
                  };
                  this.dispatchUi(ev, `ui: openPost ${row.remoteId}`);
                })
            }, (row: PostRowItem) => row.key)
          }

          if (this.screenKind.length > 0) {
            Button('Load More')
              .id('load_more_btn')
              .width('100%')
              .height(32)
              .fontSize(11)
              .onClick(() => {
                const targetTab = this.screenKind === 'rs' ? this.currentDisplayTab() : this.activeTab;
                const ev: Record<string, Object> = {
                  'name': 'scrollToEnd',
                  'tab': targetTab
                };
                this.dispatchUi(ev, `ui: scrollToEnd ${targetTab}`);
              })
          }
        }.width('100%')
      }.align(Alignment.TopStart).layoutWeight(1).width('100%')
    }.width('100%').height('100%').padding(12)
  }
}
