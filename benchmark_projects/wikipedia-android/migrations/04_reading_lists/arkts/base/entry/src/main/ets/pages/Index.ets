import { common } from '@kit.AbilityKit';
import { CallbackSavedPageOwner, SavedInput, SavedPageOwner } from '../integration/SavedPageIntegration';
import { LegacySavedStore } from '../model/LegacySavedStore';

interface LegacyArticleRow {
  article: string;
  selected: boolean;
}

interface LegacyCollectionRow {
  title: string;
}

@Entry
@Component
struct Index {
  @State selectedTab: string = 'COLLECTIONS';
  @State phase: string = 'legacy';
  @State searchDraft: string = '';
  @State searchObserveMs: number = 150;
  @State liveStep: string = 'Ready';
  @State articleRows: LegacyArticleRow[] = [
    { article: 'en:Ada_Lovelace', selected: false },
    { article: 'en:Grace_Hopper', selected: false }
  ];
  @State collectionRows: LegacyCollectionRow[] = [
    { title: 'People' }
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
  private store?: LegacySavedStore;
  private runtimeOwnerId: string = 'SavedIndex:' + String(Date.now());

  async aboutToAppear(): Promise<void> {
  }

  private syncSurface(): void {
    const state = this.store?.currentState();
    const persistence = this.store?.currentPersistence();
    this.selectedTab = String(state?.['selectedTab'] ?? 'COLLECTIONS');
    this.phase = String(state?.['phase'] ?? 'legacy');
    const nextCollections: LegacyCollectionRow[] = [];
    const seenCols: string[] = [];
    const roomCols = persistence?.['roomCollections'];
    if (Array.isArray(roomCols)) {
      for (let i = 0; i < roomCols.length; i += 1) {
        const col = roomCols[i] as Record<string, Object>;
        const title = String(col['title'] ?? '');
        if (col['isDefault'] !== true && title.length > 0 && !seenCols.includes(title)) {
          seenCols.push(title);
          nextCollections.push({ title: title });
        }
      }
    }
    if (nextCollections.length === 0) {
      nextCollections.push({ title: 'People' });
    }
    this.collectionRows = nextCollections;
  }

  private isArticleRendered(article: string): boolean {
    return this.articleRows.some((row: LegacyArticleRow) => row.article === article);
  }

  createRuntimeOwner(): SavedPageOwner {
    return new CallbackSavedPageOwner(
      async (context: common.UIAbilityContext, input: SavedInput): Promise<void> => {
        this.store = await LegacySavedStore.create(context, input);
        this.liveStep = 'mounted';
        this.syncSurface();
      },
      [
        async (): Promise<void> => { await this.store?.openSavedSurface(); this.syncSurface(); },
        async (tab: Object): Promise<void> => { await this.store?.selectSavedTab(String(tab)); this.syncSurface(); },
        async (query: Object, elapsed: Object): Promise<void> => {
          await this.store?.enterSavedSearchQuery(String(query), Number(elapsed)); this.syncSurface();
        },
        async (filter: Object): Promise<void> => { await this.store?.selectArticleFilter(String(filter)); this.syncSurface(); },
        async (): Promise<void> => { await this.store?.selectAllVisibleRows(); this.syncSurface(); },
        async (): Promise<void> => { await this.store?.openSaveArticleSheet(); this.syncSurface(); },
        async (): Promise<void> => { await this.store?.cancelUnsaveConfirmation(); this.syncSurface(); },
        async (): Promise<void> => { await this.store?.undoArticleDeletion(); this.syncSurface(); },
        async (): Promise<void> => { await this.store?.resumeQueuedCollectionToggle(); this.syncSurface(); },
        async (): Promise<void> => { await this.store?.retryPullToRefreshAndCompleteSync(); this.syncSurface(); }
      ],
      (): Record<string, Object> => this.store?.currentState() ?? {},
      (): Record<string, Object> => this.store?.currentPersistence() ?? {},
      (): boolean => false,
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
      Text(this.selectedTab + ' · ' + this.phase)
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
              .onClick(() => {
                this.liveStep = 'ui: openSavedSurface';
                void this.store?.openSavedSurface();
              })
            Button('All articles')
              .id('saved_tab_ALL_ARTICLES')
              .fontSize(11)
              .height(34)
              .layoutWeight(1)
              .onClick(() => {
                this.liveStep = 'ui: selectSavedTab(ALL_ARTICLES)';
                void this.store?.selectSavedTab('ALL_ARTICLES');
              })
            Button('Collections')
              .id('saved_tab_COLLECTIONS')
              .fontSize(11)
              .height(34)
              .layoutWeight(1)
              .onClick(() => {
                this.liveStep = 'ui: selectSavedTab(COLLECTIONS)';
                void this.store?.selectSavedTab('COLLECTIONS');
              })
          }
          .width('100%')

          Row({ space: 6 }) {
            Button('Art Asc')
              .id('sort_mode_ALL_ARTICLES_0_btn')
              .fontSize(11)
              .height(32)
              .layoutWeight(1)
              .onClick(() => { this.liveStep = 'ui: setSavedSort(ALL_ARTICLES,0)'; })
            Button('Art Desc')
              .id('sort_mode_ALL_ARTICLES_1_btn')
              .fontSize(11)
              .height(32)
              .layoutWeight(1)
              .onClick(() => { this.liveStep = 'ui: setSavedSort(ALL_ARTICLES,1)'; })
            Button('Col Asc')
              .id('sort_mode_COLLECTIONS_0_btn')
              .fontSize(11)
              .height(32)
              .layoutWeight(1)
              .onClick(() => { this.liveStep = 'ui: setSavedSort(COLLECTIONS,0)'; })
            Button('Col Desc')
              .id('sort_mode_COLLECTIONS_1_btn')
              .fontSize(11)
              .height(32)
              .layoutWeight(1)
              .onClick(() => { this.liveStep = 'ui: setSavedSort(COLLECTIONS,1)'; })
          }
          .width('100%')

          Row({ space: 6 }) {
            Button('Filter: All')
              .id('filter_ALL_ARTICLES_btn')
              .fontSize(11)
              .height(32)
              .layoutWeight(1)
              .onClick(() => {
                this.liveStep = 'ui: selectArticleFilter(ALL_ARTICLES)';
                void this.store?.selectArticleFilter('ALL_ARTICLES');
              })
            Button('Not in col')
              .id('filter_NOT_IN_COLLECTION_btn')
              .fontSize(11)
              .height(32)
              .layoutWeight(1)
              .onClick(() => {
                this.liveStep = 'ui: selectArticleFilter(NOT_IN_COLLECTION)';
                void this.store?.selectArticleFilter('NOT_IN_COLLECTION');
              })
          }
          .width('100%')

          Row({ space: 6 }) {
            Button('Search mode')
              .id('activate_saved_search_btn')
              .fontSize(11)
              .height(32)
              .layoutWeight(1)
              .onClick(() => { this.liveStep = 'ui: activateSavedSearch'; })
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
                this.liveStep = 'ui: enterSavedSearchQuery';
                void this.store?.enterSavedSearchQuery(this.searchDraft, this.searchObserveMs);
              })
            Button('Search')
              .id('saved_search_submit_btn')
              .fontSize(11)
              .height(36)
              .onClick(() => {
                this.liveStep = 'ui: enterSavedSearchQuery';
                void this.store?.enterSavedSearchQuery(this.searchDraft, this.searchObserveMs);
              })
          }
          .width('100%')

          Row({ space: 6 }) {
            Button('Select mode')
              .id('enter_selection_mode_btn')
              .fontSize(11)
              .height(32)
              .layoutWeight(1)
              .onClick(() => { this.liveStep = 'ui: enterArticleSelectionMode'; })
            Button('Select all')
              .id('select_all_visible_btn')
              .fontSize(11)
              .height(32)
              .layoutWeight(1)
              .onClick(() => {
                this.liveStep = 'ui: selectAllVisibleRows';
                void this.store?.selectAllVisibleRows();
              })
            Button('Delete sel')
              .id('delete_selected_confirm_btn')
              .fontSize(11)
              .height(32)
              .layoutWeight(1)
              .onClick(() => { this.liveStep = 'ui: deleteSelectedArticlesAndConfirm'; })
            Button('Undo del')
              .id('undo_article_deletion_btn')
              .fontSize(11)
              .height(32)
              .layoutWeight(1)
              .onClick(() => {
                this.liveStep = 'ui: undoArticleDeletion';
                void this.store?.undoArticleDeletion();
              })
          }
          .width('100%')

          Row({ space: 6 }) {
            Button('Unsave hdr')
              .id('request_unsave_header_btn')
              .fontSize(11)
              .height(32)
              .layoutWeight(1)
              .onClick(() => { this.liveStep = 'ui: requestUnsaveFromArticleHeader'; })
            Button('Cancel unsave')
              .id('cancel_unsave_confirm_btn')
              .fontSize(11)
              .height(32)
              .layoutWeight(1)
              .onClick(() => {
                this.liveStep = 'ui: cancelUnsaveConfirmation';
                void this.store?.cancelUnsaveConfirmation();
              })
            Button('Resume toggle')
              .id('resume_queued_toggle_btn')
              .fontSize(11)
              .height(32)
              .layoutWeight(1)
              .onClick(() => {
                this.liveStep = 'ui: resumeQueuedCollectionToggle';
                void this.store?.resumeQueuedCollectionToggle();
              })
          }
          .width('100%')

          Row({ space: 6 }) {
            Button('Pull refresh')
              .id('pull_to_refresh_btn')
              .fontSize(11)
              .height(32)
              .layoutWeight(1)
              .onClick(() => { this.liveStep = 'ui: pullToRefresh'; })
            Button('Dismiss login')
              .id('dismiss_login_prompt_btn')
              .fontSize(11)
              .height(32)
              .layoutWeight(1)
              .onClick(() => { this.liveStep = 'ui: dismissLoginPrompt'; })
            Button('Retry sync')
              .id('retry_sync_refresh_btn')
              .fontSize(11)
              .height(32)
              .layoutWeight(1)
              .onClick(() => {
                this.liveStep = 'ui: retryPullToRefreshAndCompleteSync';
                void this.store?.retryPullToRefreshAndCompleteSync();
              })
          }
          .width('100%')

          Text('Saved Articles').fontSize(13).fontWeight(FontWeight.Bold).width('100%')
          ForEach(this.articleRows, (row: LegacyArticleRow) => {
            Row({ space: 6 }) {
              Text(row.article).fontSize(11).layoutWeight(1)
              Button('Select')
                .id('select_article_' + row.article + '_btn')
                .fontSize(11)
                .height(32)
                .onClick(() => { this.liveStep = 'ui: selectArticleRow(' + row.article + ')'; })
              Button('Sheet')
                .id('open_save_sheet_' + row.article + '_btn')
                .fontSize(11)
                .height(32)
                .onClick(() => {
                  this.liveStep = 'ui: openSaveArticleSheet(' + row.article + ')';
                  void this.store?.openSaveArticleSheet();
                })
            }
            .width('100%')
          }, (row: LegacyArticleRow) => row.article + '|' + String(row.selected))

          Text('Save Sheet Collections').fontSize(13).fontWeight(FontWeight.Bold).width('100%')
          ForEach(this.collectionRows, (col: LegacyCollectionRow) => {
            Row({ space: 6 }) {
              Text('Collection: ' + col.title).fontSize(11).layoutWeight(1)
              Button('Toggle ' + col.title)
                .id('collection_toggle_created:' + col.title + '_btn')
                .fontSize(11)
                .height(32)
                .onClick(() => { this.liveStep = 'ui: tapRenderedCollectionToggle(' + col.title + ')'; })
            }
            .width('100%')
          }, (col: LegacyCollectionRow) => col.title)

          Text('Article Save Catalog').fontSize(13).fontWeight(FontWeight.Bold).width('100%')
          ForEach(this.catalogArticles, (article: string) => {
            Row({ space: 6 }) {
              Text(article).fontSize(11).layoutWeight(1)
              Button('Save')
                .id('save_article_' + article + '_btn')
                .fontSize(11)
                .height(32)
                .onClick(() => { this.liveStep = 'ui: saveArticleThroughSheet(' + article + ')'; })
              if (!this.isArticleRendered(article)) {
                Button('Open sheet')
                  .id('open_save_sheet_' + article + '_btn')
                  .fontSize(11)
                  .height(32)
                  .onClick(() => {
                    this.liveStep = 'ui: openSaveArticleSheet(' + article + ')';
                    void this.store?.openSaveArticleSheet();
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
