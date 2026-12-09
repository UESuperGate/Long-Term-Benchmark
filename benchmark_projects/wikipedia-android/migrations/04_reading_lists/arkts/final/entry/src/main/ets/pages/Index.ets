import { common } from '@kit.AbilityKit';
import { CallbackSavedPageOwner, SavedInput, SavedPageOwner } from '../integration/SavedPageIntegration';
import { SavedCollectionsStore } from '../model/SavedCollectionsStore';

interface UiArticleRow {
  article: string;
  collectionsLabel: string;
  selected: boolean;
}

interface UiCollectionRow {
  title: string;
  toggled: boolean;
}

@Entry
@Component
struct Index {
  @State selectedTab: string = 'ALL_ARTICLES';
  @State phase: string = 'idle';
  @State selectedFilter: string = 'ALL_ARTICLES';
  @State isRefreshing: boolean = false;
  @State searchDraft: string = '';
  @State searchObserveMs: number = 150;
  @State liveStep: string = 'Ready';
  @State articleRows: UiArticleRow[] = [
    { article: 'en:Ada_Lovelace', collectionsLabel: 'Saved', selected: false },
    { article: 'en:Grace_Hopper', collectionsLabel: 'Saved', selected: false }
  ];
  @State collectionRows: UiCollectionRow[] = [
    { title: 'People', toggled: false }
  ];
  @State catalogArticles: string[] = [
    'en:Ada_Lovelace',
    'en:Paris',
    'fr:Paris',
    'en:Cafe',
    'en:Tea',
    'en:Grace_Hopper',
    'en:Original_Title'
  ];
  private store?: SavedCollectionsStore;
  private runtimeOwnerId: string = 'SavedIndex:' + String(Date.now());

  async aboutToAppear(): Promise<void> {
  }

  private syncSurface(): void {
    const state = this.store?.currentState();
    const persistence = this.store?.currentPersistence();
    this.selectedTab = String(state?.['selectedTab'] ?? 'ALL_ARTICLES');
    this.phase = String(state?.['phase'] ?? 'content');
    this.selectedFilter = String(state?.['selectedArticleFilter'] ?? 'ALL_ARTICLES');
    this.isRefreshing = state?.['isRefreshing'] === true;

    const stateQuery = typeof state?.['searchQuery'] === 'string' ? String(state['searchQuery']) : '';
    if (stateQuery.length > 0) {
      this.searchDraft = stateQuery;
    }

    const selectedList = Array.isArray(state?.['selectedArticles'])
      ? (state?.['selectedArticles'] as string[])
      : [];

    const nextArticles: UiArticleRow[] = [];
    const seenArticles: string[] = [];
    const rawArticleRows = state?.['articleRows'];
    if (Array.isArray(rawArticleRows)) {
      for (let i = 0; i < rawArticleRows.length; i += 1) {
        const item = rawArticleRows[i] as Object;
        if (typeof item === 'string') {
          if (item.length > 0 && !seenArticles.includes(item)) {
            seenArticles.push(item);
            nextArticles.push({
              article: item,
              collectionsLabel: 'Saved',
              selected: selectedList.includes(item)
            });
          }
        } else if (item !== null && typeof item === 'object') {
          const rec = item as Record<string, Object>;
          const art = String(rec['article'] ?? '');
          const cols = Array.isArray(rec['containingCollections'])
            ? (rec['containingCollections'] as string[]).join(', ')
            : 'Saved';
          if (art.length > 0 && !seenArticles.includes(art)) {
            seenArticles.push(art);
            nextArticles.push({
              article: art,
              collectionsLabel: cols,
              selected: selectedList.includes(art)
            });
          }
        }
      }
    }
    const rawVisible = state?.['visibleArticleRows'];
    if (Array.isArray(rawVisible)) {
      for (let i = 0; i < rawVisible.length; i += 1) {
        const item = rawVisible[i] as Object;
        const art = typeof item === 'string'
          ? item
          : (item !== null && typeof item === 'object' ? String((item as Record<string, Object>)['article'] ?? '') : '');
        if (art.length > 0 && !seenArticles.includes(art)) {
          seenArticles.push(art);
          nextArticles.push({
            article: art,
            collectionsLabel: 'Saved',
            selected: selectedList.includes(art)
          });
        }
      }
    }
    if (nextArticles.length === 0) {
      nextArticles.push({ article: 'en:Ada_Lovelace', collectionsLabel: 'Saved', selected: selectedList.includes('en:Ada_Lovelace') });
      nextArticles.push({ article: 'en:Grace_Hopper', collectionsLabel: 'Saved', selected: selectedList.includes('en:Grace_Hopper') });
    }
    this.articleRows = nextArticles;

    const queued = state?.['queuedCollectionToggle'] as Record<string, Object> | undefined;
    const queuedTitle = queued !== undefined ? String(queued['title'] ?? '') : '';
    const nextCollections: UiCollectionRow[] = [];
    const seenCols: string[] = [];
    const roomCols = persistence?.['roomCollections'];
    if (Array.isArray(roomCols)) {
      for (let i = 0; i < roomCols.length; i += 1) {
        const col = roomCols[i] as Record<string, Object>;
        const title = String(col['title'] ?? '');
        if (col['isDefault'] !== true && title.length > 0 && !seenCols.includes(title)) {
          seenCols.push(title);
          nextCollections.push({ title: title, toggled: queuedTitle === title });
        }
      }
    }
    const roomLists = state?.['roomLists'];
    if (Array.isArray(roomLists)) {
      for (let i = 0; i < roomLists.length; i += 1) {
        const list = roomLists[i] as Record<string, Object>;
        const title = String(list['title'] ?? '');
        if (list['isDefault'] !== true && title.length > 0 && !seenCols.includes(title)) {
          seenCols.push(title);
          nextCollections.push({ title: title, toggled: queuedTitle === title });
        }
      }
    }
    if (nextCollections.length === 0) {
      nextCollections.push({ title: 'People', toggled: queuedTitle === 'People' });
    }
    this.collectionRows = nextCollections;

    const nextCatalog: string[] = [
      'en:Ada_Lovelace',
      'en:Paris',
      'fr:Paris',
      'en:Cafe',
      'en:Tea',
      'en:Grace_Hopper',
      'en:Original_Title'
    ];
    const stateArticle = state?.['article'];
    if (stateArticle !== undefined && typeof stateArticle === 'object' && stateArticle !== null) {
      const rec = stateArticle as Record<string, Object>;
      const lang = String(rec['language'] ?? '');
      const apiTitle = String(rec['apiTitle'] ?? '');
      const id = lang.length > 0 && apiTitle.length > 0 ? lang + ':' + apiTitle : '';
      if (id.length > 0 && !nextCatalog.includes(id)) {
        nextCatalog.push(id);
      }
    }
    this.catalogArticles = nextCatalog;
  }

  private async submitSavedSearch(): Promise<void> {
    this.liveStep = 'ui: enterSavedSearchQuery(' + this.searchDraft + ',' + String(this.searchObserveMs) + ')';
    await this.store?.enterSavedSearchQuery(this.searchDraft, this.searchObserveMs);
    this.syncSurface();
  }

  private isArticleRendered(article: string): boolean {
    return this.articleRows.some((row: UiArticleRow) => row.article === article);
  }

  createRuntimeOwner(): SavedPageOwner {
    return new CallbackSavedPageOwner(
      async (context: common.UIAbilityContext, input: SavedInput): Promise<void> => {
        this.store = await SavedCollectionsStore.create(context, input);
        this.liveStep = 'mounted';
        this.syncSurface();
      },
      [
        async (): Promise<void> => { await this.store?.openSavedSurface(); this.syncSurface(); },
        async (tab: Object): Promise<void> => { await this.store?.selectSavedTab(String(tab)); this.syncSurface(); },
        async (query: Object, elapsed: Object): Promise<void> => {
          await this.store?.enterSavedSearchQuery(String(query), Number(elapsed)); this.syncSurface();
        },
        async (filter: Object): Promise<void> => {
          await this.store?.selectArticleFilter(String(filter)); this.syncSurface();
        },
        async (): Promise<void> => { await this.store?.selectAllVisibleRows(); this.syncSurface(); },
        async (): Promise<void> => { await this.store?.openSaveArticleSheet(); this.syncSurface(); },
        async (): Promise<void> => { await this.store?.cancelUnsaveConfirmation(); this.syncSurface(); },
        async (): Promise<void> => { await this.store?.undoArticleDeletion(); this.syncSurface(); },
        async (): Promise<void> => { await this.store?.resumeQueuedCollectionToggle(); this.syncSurface(); },
        async (): Promise<void> => { await this.store?.retryPullToRefreshAndCompleteSync(); this.syncSurface(); }
      ],
      (): Record<string, Object> => this.store?.currentState() ?? {},
      (): Record<string, Object> => this.store?.currentPersistence() ?? {},
      (): boolean => true,
      (): string => this.runtimeOwnerId,
      async (step: Record<string, Object>): Promise<void> => {
        await this.store?.applyFixtureStep(step);
        this.syncSurface();
      }
    );
  }

  build() {
    Column({ space: 8 }) {
      Text('Wikipedia Saved')
        .fontSize(24)
        .fontWeight(FontWeight.Bold)
        .width('100%')
      Text('Step: ' + this.liveStep)
        .fontSize(12)
        .fontColor('#2563EB')
        .width('100%')
      Text(this.selectedTab + ' · ' + this.phase + ' · ' + this.selectedFilter + ' · ' + String(this.searchObserveMs) + 'ms')
        .fontSize(12)
        .width('100%')

      Scroll() {
        Column({ space: 8 }) {
          Row({ space: 6 }) {
            Button('Open Saved')
              .id('open_saved_surface_btn')
              .fontSize(11)
              .height(34)
              .layoutWeight(1)
              .onClick(async () => {
                this.liveStep = 'ui: openSavedSurface';
                await this.store?.openSavedSurface();
                this.syncSurface();
              })
            Button('All articles')
              .id('saved_tab_ALL_ARTICLES')
              .fontSize(11)
              .height(34)
              .layoutWeight(1)
              .onClick(async () => {
                this.liveStep = 'ui: selectSavedTab(ALL_ARTICLES)';
                await this.store?.selectSavedTab('ALL_ARTICLES');
                this.syncSurface();
              })
            Button('Collections')
              .id('saved_tab_COLLECTIONS')
              .fontSize(11)
              .height(34)
              .layoutWeight(1)
              .onClick(async () => {
                this.liveStep = 'ui: selectSavedTab(COLLECTIONS)';
                await this.store?.selectSavedTab('COLLECTIONS');
                this.syncSurface();
              })
          }
          .width('100%')

          Row({ space: 6 }) {
            Button('Art Asc')
              .id('sort_mode_ALL_ARTICLES_0_btn')
              .fontSize(11)
              .height(32)
              .layoutWeight(1)
              .onClick(async () => {
                this.liveStep = 'ui: setSavedSort(ALL_ARTICLES,0)';
                await this.store?.setSavedSort('ALL_ARTICLES', 0);
                this.syncSurface();
              })
            Button('Art Desc')
              .id('sort_mode_ALL_ARTICLES_1_btn')
              .fontSize(11)
              .height(32)
              .layoutWeight(1)
              .onClick(async () => {
                this.liveStep = 'ui: setSavedSort(ALL_ARTICLES,1)';
                await this.store?.setSavedSort('ALL_ARTICLES', 1);
                this.syncSurface();
              })
            Button('Col Asc')
              .id('sort_mode_COLLECTIONS_0_btn')
              .fontSize(11)
              .height(32)
              .layoutWeight(1)
              .onClick(async () => {
                this.liveStep = 'ui: setSavedSort(COLLECTIONS,0)';
                await this.store?.setSavedSort('COLLECTIONS', 0);
                this.syncSurface();
              })
            Button('Col Desc')
              .id('sort_mode_COLLECTIONS_1_btn')
              .fontSize(11)
              .height(32)
              .layoutWeight(1)
              .onClick(async () => {
                this.liveStep = 'ui: setSavedSort(COLLECTIONS,1)';
                await this.store?.setSavedSort('COLLECTIONS', 1);
                this.syncSurface();
              })
          }
          .width('100%')

          Row({ space: 6 }) {
            Button('Filter: All')
              .id('filter_ALL_ARTICLES_btn')
              .fontSize(11)
              .height(32)
              .layoutWeight(1)
              .onClick(async () => {
                this.liveStep = 'ui: selectArticleFilter(ALL_ARTICLES)';
                await this.store?.selectArticleFilter('ALL_ARTICLES');
                this.syncSurface();
              })
            Button('Not in col')
              .id('filter_NOT_IN_COLLECTION_btn')
              .fontSize(11)
              .height(32)
              .layoutWeight(1)
              .onClick(async () => {
                this.liveStep = 'ui: selectArticleFilter(NOT_IN_COLLECTION)';
                await this.store?.selectArticleFilter('NOT_IN_COLLECTION');
                this.syncSurface();
              })
          }
          .width('100%')

          Row({ space: 6 }) {
            Button('Search mode')
              .id('activate_saved_search_btn')
              .fontSize(11)
              .height(32)
              .layoutWeight(1)
              .onClick(() => {
                this.liveStep = 'ui: activateSavedSearch';
                this.store?.activateSavedSearch();
                this.syncSurface();
              })
            Button('100ms')
              .id('saved_search_window_100_btn')
              .fontSize(11)
              .height(32)
              .layoutWeight(1)
              .onClick(() => {
                this.searchObserveMs = 100;
                this.liveStep = 'ui: searchWindow(100ms)';
              })
            Button('150ms')
              .id('saved_search_window_150_btn')
              .fontSize(11)
              .height(32)
              .layoutWeight(1)
              .onClick(() => {
                this.searchObserveMs = 150;
                this.liveStep = 'ui: searchWindow(150ms)';
              })
          }
          .width('100%')

          Row({ space: 6 }) {
            TextInput({ text: this.searchDraft, placeholder: 'Search saved articles' })
              .id('saved_search_input')
              .layoutWeight(1)
              .onChange((value: string) => {
                this.searchDraft = value;
              })
              .onSubmit(() => {
                void this.submitSavedSearch();
              })
            Button('Search')
              .id('saved_search_submit_btn')
              .fontSize(11)
              .height(36)
              .onClick(() => {
                void this.submitSavedSearch();
              })
          }
          .width('100%')

          Row({ space: 6 }) {
            Button('Select mode')
              .id('enter_selection_mode_btn')
              .fontSize(11)
              .height(32)
              .layoutWeight(1)
              .onClick(() => {
                this.liveStep = 'ui: enterArticleSelectionMode';
                this.store?.enterArticleSelectionMode();
                this.syncSurface();
              })
            Button('Select all')
              .id('select_all_visible_btn')
              .fontSize(11)
              .height(32)
              .layoutWeight(1)
              .onClick(async () => {
                this.liveStep = 'ui: selectAllVisibleRows';
                await this.store?.selectAllVisibleRows();
                this.syncSurface();
              })
            Button('Delete sel')
              .id('delete_selected_confirm_btn')
              .fontSize(11)
              .height(32)
              .layoutWeight(1)
              .onClick(async () => {
                this.liveStep = 'ui: deleteSelectedArticlesAndConfirm';
                await this.store?.deleteSelectedArticlesAndConfirm();
                this.syncSurface();
              })
            Button('Undo del')
              .id('undo_article_deletion_btn')
              .fontSize(11)
              .height(32)
              .layoutWeight(1)
              .onClick(async () => {
                this.liveStep = 'ui: undoArticleDeletion';
                await this.store?.undoArticleDeletion();
                this.syncSurface();
              })
          }
          .width('100%')

          Row({ space: 6 }) {
            Button('Unsave hdr')
              .id('request_unsave_header_btn')
              .fontSize(11)
              .height(32)
              .layoutWeight(1)
              .onClick(() => {
                this.liveStep = 'ui: requestUnsaveFromArticleHeader';
                this.store?.requestUnsaveFromArticleHeader();
                this.syncSurface();
              })
            Button('Cancel unsave')
              .id('cancel_unsave_confirm_btn')
              .fontSize(11)
              .height(32)
              .layoutWeight(1)
              .onClick(async () => {
                this.liveStep = 'ui: cancelUnsaveConfirmation';
                await this.store?.cancelUnsaveConfirmation();
                this.syncSurface();
              })
            Button('Resume toggle')
              .id('resume_queued_toggle_btn')
              .fontSize(11)
              .height(32)
              .layoutWeight(1)
              .onClick(async () => {
                this.liveStep = 'ui: resumeQueuedCollectionToggle';
                await this.store?.resumeQueuedCollectionToggle();
                this.syncSurface();
              })
          }
          .width('100%')

          Row({ space: 6 }) {
            Button('Pull refresh')
              .id('pull_to_refresh_btn')
              .fontSize(11)
              .height(32)
              .layoutWeight(1)
              .onClick(() => {
                this.liveStep = 'ui: pullToRefresh';
                this.store?.pullToRefresh();
                this.syncSurface();
              })
            Button('Dismiss login')
              .id('dismiss_login_prompt_btn')
              .fontSize(11)
              .height(32)
              .layoutWeight(1)
              .onClick(() => {
                this.liveStep = 'ui: dismissLoginPrompt';
                this.store?.dismissLoginPrompt();
                this.syncSurface();
              })
            Button('Retry sync')
              .id('retry_sync_refresh_btn')
              .fontSize(11)
              .height(32)
              .layoutWeight(1)
              .onClick(async () => {
                this.liveStep = 'ui: retryPullToRefreshAndCompleteSync';
                await this.store?.retryPullToRefreshAndCompleteSync();
                this.syncSurface();
              })
          }
          .width('100%')

          Text('Saved Articles').fontSize(13).fontWeight(FontWeight.Bold).width('100%')
          ForEach(this.articleRows, (row: UiArticleRow) => {
            Row({ space: 6 }) {
              Text(row.article + ' [' + row.collectionsLabel + ']')
                .fontSize(11)
                .layoutWeight(1)
              Button(row.selected ? 'Selected' : 'Select')
                .id('select_article_' + row.article + '_btn')
                .fontSize(11)
                .height(32)
                .onClick(() => {
                  this.liveStep = 'ui: selectArticleRow(' + row.article + ')';
                  this.store?.selectArticleRow(row.article);
                  this.syncSurface();
                })
              Button('Sheet')
                .id('open_save_sheet_' + row.article + '_btn')
                .fontSize(11)
                .height(32)
                .onClick(async () => {
                  this.liveStep = 'ui: openSaveArticleSheet(' + row.article + ')';
                  this.store?.setActiveSheetArticle(row.article);
                  await this.store?.openSaveArticleSheet();
                  this.syncSurface();
                })
            }
            .width('100%')
          }, (row: UiArticleRow) => row.article + '|' + row.collectionsLabel + '|' + String(row.selected))

          Text('Save Sheet Collections').fontSize(13).fontWeight(FontWeight.Bold).width('100%')
          ForEach(this.collectionRows, (col: UiCollectionRow) => {
            Row({ space: 6 }) {
              Text('Collection: ' + col.title).fontSize(11).layoutWeight(1)
              Button('Toggle ' + col.title)
                .id('collection_toggle_created:' + col.title + '_btn')
                .fontSize(11)
                .height(32)
                .onClick(() => {
                  this.liveStep = 'ui: tapRenderedCollectionToggle(' + col.title + ')';
                  this.store?.tapRenderedCollectionToggle(col.title);
                  this.syncSurface();
                })
            }
            .width('100%')
          }, (col: UiCollectionRow) => col.title + '|' + String(col.toggled))

          Text('Article Save Catalog').fontSize(13).fontWeight(FontWeight.Bold).width('100%')
          ForEach(this.catalogArticles, (article: string) => {
            Row({ space: 6 }) {
              Text(article).fontSize(11).layoutWeight(1)
              Button('Save')
                .id('save_article_' + article + '_btn')
                .fontSize(11)
                .height(32)
                .onClick(async () => {
                  this.liveStep = 'ui: saveArticleThroughSheet(' + article + ')';
                  await this.store?.saveArticleThroughSheet(article);
                  this.syncSurface();
                })
              if (!this.isArticleRendered(article)) {
                Button('Open sheet')
                  .id('open_save_sheet_' + article + '_btn')
                  .fontSize(11)
                  .height(32)
                  .onClick(async () => {
                    this.liveStep = 'ui: openSaveArticleSheet(' + article + ')';
                    this.store?.setActiveSheetArticle(article);
                    await this.store?.openSaveArticleSheet();
                    this.syncSurface();
                  })
              }
            }
            .width('100%')
          }, (article: string) => article + '|' + String(this.isArticleRendered(article)))
        }
        .width('100%')
      }
      .align(Alignment.TopStart)
      .layoutWeight(1)
      .width('100%')
    }
    .width('100%')
    .height('100%')
    .padding(16)
  }
}
