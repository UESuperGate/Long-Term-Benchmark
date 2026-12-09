import { common } from '@kit.AbilityKit';
import { SearchOwner } from '../benchmark/SearchOwner';

class LexicalRowItem {
  index: number = 0;
  title: string = '';
}

/** Screen entry (base): renders interactive real-UI controls bound to SearchOwner. */
@Entry
@Component
struct Index {
  @StorageProp('appManagedByHarness') managedByHarness: boolean = false;
  @StorageProp('appLiveStep') liveStep: string = 'Ready';
  @StorageProp('appLiveSummary') @Watch('onSnapshotChanged') summary: string = '{}';
  @StorageProp('appUiRevision') @Watch('onSnapshotChanged') uiRevision: number = 0;

  @State activityName: string = 'none';
  @State snackbarMessage: string = '';
  @State snackbarActionLabel: string = '';
  @State hasSearch: boolean = false;
  @State searchLanguage: string = 'en';
  @State searchLanguages: string[] = ['en'];
  @State lexicalResults: LexicalRowItem[] = [];
  @State noResultsVisible: boolean = false;

  @State hasPage: boolean = false;
  @State pageTitle: string = '';
  @State pageFragment: string = '';

  @State hasSettings: boolean = false;

  @State queryInputText: string = '';
  @State recentSearchText: string = '';

  private owner: SearchOwner | null = null;
  private suppressTextSync: boolean = false;
  private lastSnapQuery: string = '';

  aboutToAppear(): void {
    const owner = new SearchOwner(getContext(this) as common.UIAbilityContext);
    this.owner = owner;
    AppStorage.setOrCreate('appScreenOwner', owner);
    if (!this.managedByHarness) {
      const given: Record<string, Object> = {};
      owner.mount(given);
      const initialEvent: Record<string, Object> = { 'name': 'openSearch', 'invokeSource': 'search' };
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

  onBackPress(): boolean {
    const ev: Record<string, Object> = { 'name': 'pressBack' };
    this.dispatchUi(ev, 'ui: pressBack');
    return true;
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
      this.activityName = typeof snap['activity'] === 'string' ? (snap['activity'] as string) : 'none';

      const sb = snap['activeSnackbar'] as Record<string, Object | null> | null;
      if (sb !== null && sb !== undefined) {
        this.snackbarMessage = typeof sb['message'] === 'string' ? (sb['message'] as string) : '';
        this.snackbarActionLabel = typeof sb['actionLabel'] === 'string' ? (sb['actionLabel'] as string) : '';
      } else {
        this.snackbarMessage = '';
        this.snackbarActionLabel = '';
      }

      const search = snap['search'] as Record<string, Object | null> | null;
      if (search !== null && search !== undefined) {
        this.hasSearch = true;
        this.searchLanguage = typeof search['languageCode'] === 'string' ? (search['languageCode'] as string) : 'en';
        if (Array.isArray(search['languageCodes'])) {
          this.searchLanguages = (search['languageCodes'] as string[]).slice();
        } else {
          const fallbackLangs: string[] = [];
          fallbackLangs.push(this.searchLanguage);
          this.searchLanguages = fallbackLangs;
        }
        this.noResultsVisible = search['noResultsVisible'] === true;

        const nextQuery = typeof search['query'] === 'string' ? (search['query'] as string) : '';
        if (nextQuery !== this.lastSnapQuery && this.queryInputText === this.lastSnapQuery) {
          this.suppressTextSync = true;
          this.queryInputText = nextQuery;
          this.suppressTextSync = false;
        } else if (nextQuery.length === 0 && this.queryInputText.length > 0 && this.lastSnapQuery.length > 0) {
          this.suppressTextSync = true;
          this.queryInputText = '';
          this.suppressTextSync = false;
        }
        this.lastSnapQuery = nextQuery;

        const rawLex = Array.isArray(search['lexicalResults'])
          ? (search['lexicalResults'] as Record<string, Object | null>[])
          : [];
        const lexRows: LexicalRowItem[] = [];
        for (let i = 0; i < rawLex.length; i++) {
          const item = new LexicalRowItem();
          item.index = i;
          item.title = String(rawLex[i]['title'] ?? '');
          lexRows.push(item);
        }
        this.lexicalResults = lexRows;
      } else {
        this.hasSearch = false;
        this.lexicalResults = [];
        this.lastSnapQuery = '';
        if (this.queryInputText.length > 0) {
          this.suppressTextSync = true;
          this.queryInputText = '';
          this.suppressTextSync = false;
        }
      }

      const page = snap['page'] as Record<string, Object | null> | null;
      if (page !== null && page !== undefined && this.activityName === 'PageActivity') {
        this.hasPage = true;
        this.pageTitle = typeof page['title'] === 'string' ? (page['title'] as string) : 'none';
        this.pageFragment = typeof page['fragment'] === 'string' ? (page['fragment'] as string) : '';
      } else {
        this.hasPage = false;
        this.pageTitle = '';
        this.pageFragment = '';
      }

      const settings = snap['settings'] as Record<string, Object | null> | null;
      this.hasSettings = settings !== null && settings !== undefined;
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
      Text('Wikipedia semantic search (base)').fontSize(17).fontWeight(FontWeight.Bold)
      Text(this.liveStep).fontSize(11).fontColor('#3366CC').maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })

      Row({ space: 6 }) {
        Button('Feed')
          .id('open_search_feed_bar')
          .height(32)
          .fontSize(12)
          .onClick(() => {
            const ev: Record<string, Object> = { 'name': 'openSearch', 'invokeSource': 'feed_bar' };
            this.dispatchUi(ev, 'ui: openSearch feed_bar');
          })
        Button('Search')
          .id('open_search_search')
          .height(32)
          .fontSize(12)
          .onClick(() => {
            const ev: Record<string, Object> = { 'name': 'openSearch', 'invokeSource': 'search' };
            this.dispatchUi(ev, 'ui: openSearch search');
          })
        Button('Places')
          .id('open_search_places')
          .height(32)
          .fontSize(12)
          .onClick(() => {
            const ev: Record<string, Object> = { 'name': 'openSearch', 'invokeSource': 'places' };
            this.dispatchUi(ev, 'ui: openSearch places');
          })
        Button('Settings')
          .id('open_settings_btn')
          .height(32)
          .fontSize(12)
          .onClick(() => {
            const ev: Record<string, Object> = { 'name': 'openSettings' };
            this.dispatchUi(ev, 'ui: openSettings');
          })
      }.width('100%')

      Text(`Activity: ${this.activityName}`).fontSize(11).fontColor('#444444').width('100%')

      if (this.snackbarMessage.length > 0) {
        Row({ space: 8 }) {
          Text(this.snackbarMessage)
            .fontSize(11)
            .fontColor('#FFFFFF')
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .layoutWeight(1)
          if (this.snackbarActionLabel.length > 0) {
            Button(this.snackbarActionLabel)
              .id('snackbar_action_btn')
              .height(30)
              .fontSize(11)
              .onClick(() => {
                const ev: Record<string, Object> = { 'name': 'tapSnackbarAction' };
                this.dispatchUi(ev, 'ui: tapSnackbarAction');
              })
          }
        }.width('100%').padding(6).backgroundColor('#323232')
      }

      Scroll() {
        Column({ space: 8 }) {
          if (this.hasPage) {
            Column({ space: 6 }) {
              Text(`Page: ${this.pageTitle}${this.pageFragment.length > 0 ? `#${this.pageFragment}` : ''}`)
                .fontSize(12)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .width('100%')
              Row({ space: 8 }) {
                Button('Open Side Panel')
                  .id('page_open_side_panel_btn')
                  .height(34)
                  .fontSize(12)
                  .onClick(() => {
                    const ev: Record<string, Object> = { 'name': 'openSidePanel' };
                    this.dispatchUi(ev, 'ui: openSidePanel');
                  })
                Button('Text Selection')
                  .id('page_open_text_selection_btn')
                  .height(34)
                  .fontSize(12)
                  .onClick(() => {
                    const ev: Record<string, Object> = { 'name': 'openTextSelection' };
                    this.dispatchUi(ev, 'ui: openTextSelection');
                  })
              }.width('100%')
            }.width('100%').padding(8).backgroundColor('#F4F8F2')
          }

          if (this.hasSearch) {
            Column({ space: 6 }) {
              Row({ space: 6 }) {
                ForEach(this.searchLanguages, (code: string) => {
                  Button(code === this.searchLanguage ? `[${code}]` : code)
                    .id(`search_lang_tab_${code}`)
                    .height(30)
                    .fontSize(11)
                    .onClick(() => {
                      const ev: Record<string, Object> = { 'name': 'selectSearchLanguage', 'language': code };
                      this.dispatchUi(ev, `ui: selectSearchLanguage ${code}`);
                    })
                }, (code: string) => code)
              }.width('100%')

              Row({ space: 6 }) {
                TextInput({ placeholder: 'Search Wikipedia...', text: this.queryInputText })
                  .id('search_query_input')
                  .height(36)
                  .fontSize(12)
                  .layoutWeight(1)
                  .onChange((val: string) => {
                    this.queryInputText = val;
                    if (this.suppressTextSync) {
                      return;
                    }
                    const ev: Record<string, Object> = { 'name': 'typeQuery', 'query': val };
                    this.dispatchUi(ev, 'ui: typeQuery');
                  })
                Button('Clear')
                  .id('search_query_clear_btn')
                  .height(34)
                  .fontSize(11)
                  .onClick(() => {
                    this.suppressTextSync = true;
                    this.queryInputText = '';
                    this.suppressTextSync = false;
                    this.lastSnapQuery = '';
                  })
              }.width('100%')

              Row({ space: 6 }) {
                TextInput({ placeholder: 'Recent search...', text: this.recentSearchText })
                  .id('recent_search_input')
                  .height(36)
                  .fontSize(12)
                  .layoutWeight(1)
                  .onChange((val: string) => {
                    this.recentSearchText = val;
                  })
                Button('Recent Go')
                  .id('recent_search_submit_btn')
                  .height(34)
                  .fontSize(11)
                  .labelStyle({ overflow: TextOverflow.Ellipsis, maxLines: 1 })
                  .onClick(() => {
                    const q = this.recentSearchText;
                    this.recentSearchText = '';
                    const ev: Record<string, Object> = { 'name': 'tapRecentSearch', 'query': q };
                    this.dispatchUi(ev, 'ui: tapRecentSearch');
                  })
              }.width('100%')

              ForEach(this.lexicalResults, (item: LexicalRowItem) => {
                Button(item.title)
                  .id(`lexical_result_${item.index}`)
                  .width('100%')
                  .height(34)
                  .fontSize(12)
                  .labelStyle({ overflow: TextOverflow.Ellipsis, maxLines: 1 })
                  .onClick(() => {
                    const ev: Record<string, Object> = { 'name': 'tapLexicalResult', 'index': item.index };
                    this.dispatchUi(ev, `ui: tapLexicalResult ${item.index}`);
                  })
              }, (item: LexicalRowItem) => `${item.index}:${item.title}`)

              if (this.noResultsVisible) {
                Text('No results found').fontSize(12).fontColor('#666666').width('100%')
              }
            }.width('100%').padding(8).backgroundColor('#F7F7F7')
          }

          if (this.hasSettings) {
            Column({ space: 6 }) {
              Text('Settings (base)').fontSize(12).fontWeight(FontWeight.Medium).width('100%')
            }.width('100%').padding(8).backgroundColor('#FFF6EC')
          }
        }.width('100%')
      }.align(Alignment.TopStart).layoutWeight(1).width('100%')
    }.width('100%').height('100%').padding(12)
  }
}
