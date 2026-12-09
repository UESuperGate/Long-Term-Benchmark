import { common } from '@kit.AbilityKit';
import { SearchOwner } from '../benchmark/SearchOwner';

class LexicalRowItem {
  index: number = 0;
  title: string = '';
}

class SemanticResultItem {
  index: number = 0;
  label: string = '';
}

/** Screen entry (final): renders interactive real-UI controls bound to SearchOwner. */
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
  @State hasEntryCard: boolean = false;
  @State entryCardTerm: string = '';
  @State lexicalResults: LexicalRowItem[] = [];
  @State noResultsVisible: boolean = false;

  @State dialogType: string = '';
  @State dialogStatus: string = 'loading';
  @State dialogLanguage: string = 'en';
  @State dialogDirection: string = 'ltr';
  @State dialogSampleTitle: string = '';
  @State semanticResults: SemanticResultItem[] = [];
  @State cardFeedbackVisible: boolean = false;
  @State cardFeedbackPositive: string = 'none';
  @State feedbackDialogRating: string = 'none';

  @State hasPage: boolean = false;
  @State pageTitle: string = '';
  @State pageFragment: string = '';

  @State hasSettings: boolean = false;
  @State settingsSemanticVisible: boolean = false;
  @State settingsSemanticEnabled: boolean = false;

  @State queryInputText: string = '';
  @State recentSearchText: string = '';
  @State semanticFeedbackText: string = '';
  @State feedbackDialogText: string = '';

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

        const ec = search['entryCard'] as Record<string, Object | null> | null;
        if (ec !== null && ec !== undefined) {
          this.hasEntryCard = true;
          this.entryCardTerm = typeof ec['searchTerm'] === 'string' ? (ec['searchTerm'] as string) : '';
        } else {
          this.hasEntryCard = false;
          this.entryCardTerm = '';
        }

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
        this.hasEntryCard = false;
        this.lexicalResults = [];
        this.lastSnapQuery = '';
        if (this.queryInputText.length > 0) {
          this.suppressTextSync = true;
          this.queryInputText = '';
          this.suppressTextSync = false;
        }
      }

      const dlg = snap['dialog'] as Record<string, Object | null> | null;
      if (dlg !== null && dlg !== undefined) {
        this.dialogType = typeof dlg['type'] === 'string' ? (dlg['type'] as string) : '';
        this.dialogStatus = typeof dlg['status'] === 'string' ? (dlg['status'] as string) : 'loading';
        this.dialogLanguage = typeof dlg['languageCode'] === 'string' ? (dlg['languageCode'] as string) : 'en';
        this.dialogDirection = typeof dlg['layoutDirection'] === 'string' ? (dlg['layoutDirection'] as string) : 'ltr';
        this.dialogSampleTitle = typeof dlg['sampleTitle'] === 'string' ? (dlg['sampleTitle'] as string) : '';

        const rawRes = Array.isArray(dlg['results']) ? (dlg['results'] as Record<string, Object | null>[]) : [];
        const resRows: SemanticResultItem[] = [];
        for (let i = 0; i < rawRes.length; i++) {
          const r = new SemanticResultItem();
          r.index = i;
          const title = String(rawRes[i]['title'] ?? '');
          const sec = typeof rawRes[i]['sectionTitle'] === 'string' ? (rawRes[i]['sectionTitle'] as string) : '';
          r.label = sec.length > 0 ? `${title} · ${sec}` : title;
          resRows.push(r);
        }
        this.semanticResults = resRows;

        const fb = dlg['feedback'] as Record<string, Object | null> | null;
        if (fb !== null && fb !== undefined) {
          this.cardFeedbackVisible = fb['isVisible'] === true;
          this.cardFeedbackPositive = typeof fb['isPositive'] === 'boolean'
            ? String(fb['isPositive'])
            : 'none';
        } else {
          this.cardFeedbackVisible = false;
          this.cardFeedbackPositive = 'none';
        }
        this.feedbackDialogRating = typeof dlg['selectedRating'] === 'boolean'
          ? String(dlg['selectedRating'])
          : 'none';
      } else {
        this.dialogType = '';
        this.semanticResults = [];
        this.cardFeedbackVisible = false;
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
      if (settings !== null && settings !== undefined) {
        this.hasSettings = true;
        const sem = settings['semanticSearch'] as Record<string, Object | null> | null;
        if (sem !== null && sem !== undefined && sem['visible'] === true) {
          this.settingsSemanticVisible = true;
          this.settingsSemanticEnabled = sem['enabled'] === true;
        } else {
          this.settingsSemanticVisible = false;
          this.settingsSemanticEnabled = false;
        }
      } else {
        this.hasSettings = false;
        this.settingsSemanticVisible = false;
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
      Text('Wikipedia semantic search').fontSize(17).fontWeight(FontWeight.Bold)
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
          if (this.dialogType === 'semanticResults') {
            Column({ space: 6 }) {
              Row({ space: 6 }) {
                Text(`Semantic Results [${this.dialogStatus}] (${this.dialogLanguage}/${this.dialogDirection})`)
                  .fontSize(12)
                  .fontWeight(FontWeight.Medium)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .layoutWeight(1)
                if (this.dialogStatus === 'error') {
                  Button('Retry')
                    .id('semantic_results_retry_btn')
                    .height(32)
                    .fontSize(11)
                    .onClick(() => {
                      const ev: Record<string, Object> = { 'name': 'retrySemanticSearch' };
                      this.dispatchUi(ev, 'ui: retrySemanticSearch');
                    })
                }
                Button('Close')
                  .id('semantic_results_close_btn')
                  .height(32)
                  .fontSize(11)
                  .onClick(() => {
                    const ev: Record<string, Object> = { 'name': 'closeSemanticResults' };
                    this.dispatchUi(ev, 'ui: closeSemanticResults');
                  })
              }.width('100%')

              ForEach(this.semanticResults, (item: SemanticResultItem) => {
                Button(item.label)
                  .id(`semantic_result_${item.index}`)
                  .width('100%')
                  .height(34)
                  .fontSize(12)
                  .labelStyle({ overflow: TextOverflow.Ellipsis, maxLines: 1 })
                  .onClick(() => {
                    const ev: Record<string, Object> = { 'name': 'tapSemanticResult', 'index': item.index };
                    this.dispatchUi(ev, `ui: tapSemanticResult ${item.index}`);
                  })
              }, (item: SemanticResultItem) => `${item.index}:${item.label}`)

              if (this.cardFeedbackVisible) {
                Row({ space: 8 }) {
                  Row() {
                    Button(this.cardFeedbackPositive === 'true' ? '[Helpful]' : 'Helpful')
                      .id('semantic_feedback_rate_True')
                      .height(32)
                      .fontSize(11)
                      .onClick(() => {
                        const ev: Record<string, Object> = { 'name': 'rateSemanticFeedback', 'isPositive': true };
                        this.dispatchUi(ev, 'ui: rateSemanticFeedback true');
                      })
                  }.id('semantic_feedback_rate_true')
                  Row() {
                    Button(this.cardFeedbackPositive === 'false' ? '[Not helpful]' : 'Not helpful')
                      .id('semantic_feedback_rate_False')
                      .height(32)
                      .fontSize(11)
                      .onClick(() => {
                        const ev: Record<string, Object> = { 'name': 'rateSemanticFeedback', 'isPositive': false };
                        this.dispatchUi(ev, 'ui: rateSemanticFeedback false');
                      })
                  }.id('semantic_feedback_rate_false')
                }.width('100%')

                Row({ space: 6 }) {
                  TextInput({ placeholder: 'Feedback comment...', text: this.semanticFeedbackText })
                    .id('semantic_feedback_input')
                    .height(36)
                    .fontSize(12)
                    .layoutWeight(1)
                    .onChange((val: string) => {
                      this.semanticFeedbackText = val;
                    })
                  Button('Submit')
                    .id('semantic_feedback_submit_btn')
                    .height(34)
                    .fontSize(12)
                    .onClick(() => {
                      const txt = this.semanticFeedbackText;
                      this.semanticFeedbackText = '';
                      const ev: Record<string, Object> = { 'name': 'submitSemanticFeedback', 'text': txt };
                      this.dispatchUi(ev, 'ui: submitSemanticFeedback');
                    })
                }.width('100%')
              }
            }.width('100%').padding(8).backgroundColor('#EEF4FF')
          } else if (this.dialogType === 'semanticInfo') {
            Column({ space: 6 }) {
              Text(`About Semantic Search (${this.dialogLanguage}) · ${this.dialogSampleTitle}`).fontSize(12).width('100%')
              Row({ space: 8 }) {
                Button('Learn more')
                  .id('info_learn_more_btn')
                  .height(34)
                  .fontSize(12)
                  .onClick(() => {
                    const ev: Record<string, Object> = { 'name': 'tapInfoLearnMore' };
                    this.dispatchUi(ev, 'ui: tapInfoLearnMore');
                  })
                Button('Close')
                  .id('info_close_btn')
                  .height(34)
                  .fontSize(12)
                  .onClick(() => {
                    const ev: Record<string, Object> = { 'name': 'closeInfoDialog' };
                    this.dispatchUi(ev, 'ui: closeInfoDialog');
                  })
              }.width('100%')
            }.width('100%').padding(8).backgroundColor('#EEF4FF')
          } else if (this.dialogType === 'semanticFeedback') {
            Column({ space: 6 }) {
              Text(`Article Feedback · rating=${this.feedbackDialogRating}`).fontSize(12).width('100%')
              Row({ space: 6 }) {
                Row() {
                  Button('Helpful')
                    .id('feedback_dialog_rate_True')
                    .height(32)
                    .fontSize(11)
                    .onClick(() => {
                      const ev: Record<string, Object> = { 'name': 'rateFeedbackDialog', 'isPositive': true };
                      this.dispatchUi(ev, 'ui: rateFeedbackDialog true');
                    })
                }.id('feedback_dialog_rate_true')
                Row() {
                  Button('Not helpful')
                    .id('feedback_dialog_rate_False')
                    .height(32)
                    .fontSize(11)
                    .onClick(() => {
                      const ev: Record<string, Object> = { 'name': 'rateFeedbackDialog', 'isPositive': false };
                      this.dispatchUi(ev, 'ui: rateFeedbackDialog false');
                    })
                }.id('feedback_dialog_rate_false')
                Button('Close')
                  .id('feedback_dialog_close_btn')
                  .height(32)
                  .fontSize(11)
                  .onClick(() => {
                    const ev: Record<string, Object> = { 'name': 'closeFeedbackDialog' };
                    this.dispatchUi(ev, 'ui: closeFeedbackDialog');
                  })
              }.width('100%')

              Row({ space: 6 }) {
                TextInput({ placeholder: 'Article feedback...', text: this.feedbackDialogText })
                  .id('feedback_dialog_input')
                  .height(36)
                  .fontSize(12)
                  .layoutWeight(1)
                  .onChange((val: string) => {
                    this.feedbackDialogText = val;
                  })
                Button('Submit')
                  .id('feedback_dialog_submit_btn')
                  .height(34)
                  .fontSize(12)
                  .onClick(() => {
                    const txt = this.feedbackDialogText;
                    this.feedbackDialogText = '';
                    const ev: Record<string, Object> = { 'name': 'submitFeedbackDialog', 'text': txt };
                    this.dispatchUi(ev, 'ui: submitFeedbackDialog');
                  })
              }.width('100%')
            }.width('100%').padding(8).backgroundColor('#EEF4FF')
          }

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

              if (this.hasEntryCard) {
                Row({ space: 6 }) {
                  Button(`Semantic: ${this.entryCardTerm}`)
                    .id('semantic_entry_card_btn')
                    .height(34)
                    .fontSize(12)
                    .layoutWeight(1)
                    .labelStyle({ overflow: TextOverflow.Ellipsis, maxLines: 1 })
                    .onClick(() => {
                      const ev: Record<string, Object> = { 'name': 'tapSemanticSearchEntryCard' };
                      this.dispatchUi(ev, 'ui: tapSemanticSearchEntryCard');
                    })
                  Button('Info')
                    .id('semantic_entry_info_btn')
                    .height(34)
                    .fontSize(11)
                    .onClick(() => {
                      const ev: Record<string, Object> = { 'name': 'tapSemanticSearchInfo' };
                      this.dispatchUi(ev, 'ui: tapSemanticSearchInfo');
                    })
                  Button('X')
                    .id('semantic_entry_close_btn')
                    .height(34)
                    .fontSize(11)
                    .onClick(() => {
                      const ev: Record<string, Object> = { 'name': 'tapSemanticSearchClose' };
                      this.dispatchUi(ev, 'ui: tapSemanticSearchClose');
                    })
                }.width('100%').padding(6).backgroundColor('#E6F0FF')
              }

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
              Text('Settings').fontSize(12).fontWeight(FontWeight.Medium).width('100%')
              if (this.settingsSemanticVisible) {
                Button(`Semantic Search: ${this.settingsSemanticEnabled ? 'ON' : 'OFF'}`)
                  .id('pref_toggle_semanticSearchEnabled')
                  .width('100%')
                  .height(34)
                  .fontSize(12)
                  .onClick(() => {
                    const ev: Record<string, Object> = {
                      'name': 'togglePreference',
                      'key': 'semanticSearchEnabled',
                      'value': !this.settingsSemanticEnabled,
                    };
                    this.dispatchUi(ev, `ui: togglePreference ${!this.settingsSemanticEnabled}`);
                  })
              }
            }.width('100%').padding(8).backgroundColor('#FFF6EC')
          }
        }.width('100%')
      }.align(Alignment.TopStart).layoutWeight(1).width('100%')
    }.width('100%').height('100%').padding(12)
  }
}
