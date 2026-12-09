import { common } from '@kit.AbilityKit';
import { PlacesGamesFeedOwner } from '../benchmark/PlacesGamesFeedOwner';

class SettingsModuleRow {
  key: string = '';
  label: string = '';
  hidden: boolean = false;
}

class FeedConfigRow {
  cfgType: string = '';
  title: string = '';
}

class PlacesCardRow {
  index: number = 0;
  label: string = '';
}

class GameCardRow {
  index: number = 0;
  cardType: string = '';
  summary: string = '';
  buttonText: string = '';
  event1Text: string = '';
  event2Text: string = '';
  promptTitle: string = '';
  promptButtonText: string = '';
}

/** Screen entry for Wikipedia final (r/50598): renders interactive For You Places, Games, and Settings controls. */
@Entry
@Component
struct Index {
  @StorageProp('appManagedByHarness') managedByHarness: boolean = false;
  @StorageProp('appLiveStep') liveStep: string = 'Ready';
  @StorageProp('appLiveSummary') @Watch('onSnapshotChanged') summary: string = '{}';
  @StorageProp('appUiRevision') @Watch('onSnapshotChanged') uiRevision: number = 0;

  @State activityName: string = '';
  @State selectedTab: string = 'FOR_YOU';
  @State wikiSiteLanguage: string = 'en';
  @State feedLanguages: string[] = [];
  @State hasSnackbar: boolean = false;
  @State snackbarMessage: string = '';
  @State snackbarActionLabel: string = 'Undo';

  @State isInitialLoading: boolean = false;
  @State feedError: string = '';
  @State emptyState: string = '';
  @State moduleKeys: string[] = [];

  @State placesMode: string = '';
  @State placesPromptTitle: string = '';
  @State placesPromptButtonText: string = '';
  @State placesCards: PlacesCardRow[] = [];

  @State gamesLoading: boolean = false;
  @State gameCards: GameCardRow[] = [];

  @State hasSettings: boolean = false;
  @State settingsScreen: string = 'forYouModules';
  @State allOffDialogVisible: boolean = false;
  @State settingsModules: SettingsModuleRow[] = [];
  @State feedConfigRows: FeedConfigRow[] = [];

  private owner: PlacesGamesFeedOwner | null = null;

  aboutToAppear(): void {
    const owner = new PlacesGamesFeedOwner(getContext(this) as common.UIAbilityContext);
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

  private dispatchUi(event: Record<string, Object>, label: string): void {
    if (this.owner === null) {
      return;
    }
    this.owner.dispatch(event).then(() => {
      this.syncFromOwner(label);
    });
  }

  private moduleTitle(key: string): string {
    if (key === 'BASED_ON_INTEREST') {
      return 'Based on your interests';
    }
    if (key === 'BECAUSE_YOU_READ') {
      return 'Because you read';
    }
    if (key === 'CONTINUE_READING') {
      return 'Continue reading';
    }
    if (key === 'PLACES_OF_INTEREST') {
      return 'Places of interest';
    }
    if (key === 'GAMES') {
      return 'Games';
    }
    return key;
  }

  private configTitle(cfgType: string): string {
    if (cfgType === 'INTERESTS') {
      return 'Your interests';
    }
    if (cfgType === 'LOCATION') {
      return 'Your location';
    }
    if (cfgType === 'READING_HISTORY') {
      return 'Reading history';
    }
    if (cfgType === 'LANGUAGES') {
      return 'Languages';
    }
    return cfgType;
  }

  private parseSummary(raw: string): void {
    if (!raw || raw[0] !== '{') {
      return;
    }
    try {
      const snap = JSON.parse(raw) as Record<string, Object | null>;
      this.activityName = typeof snap['activity'] === 'string' ? (snap['activity'] as string) : '';
      this.selectedTab = typeof snap['selectedTab'] === 'string' ? (snap['selectedTab'] as string) : 'FOR_YOU';
      this.wikiSiteLanguage = typeof snap['wikiSiteLanguage'] === 'string' ? (snap['wikiSiteLanguage'] as string) : 'en';

      if (this.owner !== null) {
        this.feedLanguages = this.owner.uiFeedLanguages();
        const snack = this.owner.uiActiveSnackbar();
        if (snack !== null) {
          this.hasSnackbar = true;
          this.snackbarMessage = typeof snack['message'] === 'string' ? (snack['message'] as string) : '';
          const act = typeof snack['actionLabel'] === 'string' ? (snack['actionLabel'] as string) : '';
          this.snackbarActionLabel = act.length > 0 ? act : 'Undo';
        } else {
          this.hasSnackbar = false;
          this.snackbarMessage = '';
        }
      }

      const fy = (snap['forYou'] as Record<string, Object | null> | null) ?? {};
      this.isInitialLoading = fy['isInitialLoading'] === true;
      this.feedError = typeof fy['error'] === 'string' ? (fy['error'] as string) : '';
      this.emptyState = typeof fy['emptyState'] === 'string' ? (fy['emptyState'] as string) : '';
      this.moduleKeys = Array.isArray(fy['moduleKeys']) ? (fy['moduleKeys'] as string[]).slice() : [];

      const places = fy['placesModule'] as Record<string, Object | null> | null;
      if (places !== null && places !== undefined) {
        this.placesMode = typeof places['mode'] === 'string' ? (places['mode'] as string) : '';
        const prompt = places['promptCard'] as Record<string, Object | null> | null;
        if (prompt !== null && prompt !== undefined) {
          this.placesPromptTitle = typeof prompt['title'] === 'string' ? (prompt['title'] as string) : '';
          this.placesPromptButtonText = typeof prompt['buttonText'] === 'string' ? (prompt['buttonText'] as string) : 'Go to Places';
        } else {
          this.placesPromptTitle = '';
          this.placesPromptButtonText = '';
        }
        const rawCards = Array.isArray(places['cards']) ? (places['cards'] as Record<string, Object | null>[]) : [];
        const pRows: PlacesCardRow[] = [];
        for (let i = 0; i < rawCards.length; i++) {
          const item = rawCards[i];
          const title = typeof item['displayText'] === 'string'
            ? (item['displayText'] as string)
            : String(item['title'] ?? '');
          const dist = typeof item['distance'] === 'string' ? (item['distance'] as string) : '';
          const footer = typeof item['footerText'] === 'string' ? (item['footerText'] as string) : '';
          const row = new PlacesCardRow();
          row.index = i;
          row.label = `${title} · ${dist} · ${footer}`;
          pRows.push(row);
        }
        this.placesCards = pRows;
      } else {
        this.placesMode = '';
        this.placesPromptTitle = '';
        this.placesPromptButtonText = '';
        this.placesCards = [];
      }

      const games = fy['gamesModule'] as Record<string, Object | null> | null;
      if (games !== null && games !== undefined) {
        this.gamesLoading = games['isLoading'] === true;
        const rawCards = Array.isArray(games['cards']) ? (games['cards'] as Record<string, Object | null>[]) : [];
        const gRows: GameCardRow[] = [];
        for (let i = 0; i < rawCards.length; i++) {
          const item = rawCards[i];
          const row = new GameCardRow();
          row.index = i;
          row.cardType = typeof item['type'] === 'string' ? (item['type'] as string) : '';
          if (row.cardType === 'wikiGame') {
            const gameName = typeof item['game'] === 'string' ? (item['game'] as string) : '';
            const dateStr = typeof item['date'] === 'string' ? (item['date'] as string) : '';
            const gs = typeof item['gameState'] === 'string' ? (item['gameState'] as string) : '';
            let sum = `${gameName} · ${dateStr} · ${gs}`;
            if (typeof item['currentQuestion'] === 'number') {
              sum += ` · Q${item['currentQuestion']}`;
            }
            if (typeof item['score'] === 'number') {
              sum += ` · ${item['score']}/${item['totalQuestions']} (streak ${item['currentStreak']})`;
            }
            row.summary = sum;
            row.buttonText = typeof item['buttonText'] === 'string' ? (item['buttonText'] as string) : 'Play';
            const ev1 = item['event1'] as Record<string, Object | null> | null;
            const ev2 = item['event2'] as Record<string, Object | null> | null;
            row.event1Text = ev1 !== null && ev1 !== undefined ? String(ev1['text'] ?? '') : '';
            row.event2Text = ev2 !== null && ev2 !== undefined ? String(ev2['text'] ?? '') : '';
          } else if (row.cardType === 'gamesPrompt') {
            row.promptTitle = typeof item['title'] === 'string' ? (item['title'] as string) : '';
            row.promptButtonText = typeof item['buttonText'] === 'string' ? (item['buttonText'] as string) : 'Games hub';
          }
          gRows.push(row);
        }
        this.gameCards = gRows;
      } else {
        this.gamesLoading = false;
        this.gameCards = [];
      }

      const settings = snap['settings'] as Record<string, Object | null> | null;
      if (settings !== null && settings !== undefined) {
        this.hasSettings = true;
        this.settingsScreen = typeof settings['screen'] === 'string' ? (settings['screen'] as string) : 'forYouModules';
        this.allOffDialogVisible = settings['allOffDialogVisible'] === true;
        const avail = Array.isArray(settings['availableModuleKeys']) ? (settings['availableModuleKeys'] as string[]) : [];
        const hidden = Array.isArray(settings['hiddenModuleKeys']) ? (settings['hiddenModuleKeys'] as string[]) : [];
        const modRows: SettingsModuleRow[] = [];
        for (let i = 0; i < avail.length; i++) {
          const k = avail[i];
          const isHidden = hidden.indexOf(k) >= 0;
          const r = new SettingsModuleRow();
          r.key = k;
          r.hidden = isHidden;
          r.label = `${isHidden ? '[OFF]' : '[ON]'} ${this.moduleTitle(k)}`;
          modRows.push(r);
        }
        this.settingsModules = modRows;

        const cfg = Array.isArray(settings['feedConfigTypes']) ? (settings['feedConfigTypes'] as string[]) : [];
        const cfgRows: FeedConfigRow[] = [];
        for (let i = 0; i < cfg.length; i++) {
          const c = new FeedConfigRow();
          c.cfgType = cfg[i];
          c.title = this.configTitle(cfg[i]);
          cfgRows.push(c);
        }
        this.feedConfigRows = cfgRows;
      } else {
        this.hasSettings = false;
        this.allOffDialogVisible = false;
        this.settingsModules = [];
        this.feedConfigRows = [];
      }
    } catch (_e) {
    }
  }

  build() {
    Column({ space: 6 }) {
      Text('Wikipedia For You (r/50598)').fontSize(16).fontWeight(FontWeight.Bold).width('100%')
      Text(this.liveStep).fontSize(11).fontColor('#3366CC').width('100%')

      Row({ space: 8 }) {
        Button('Open Feed')
          .id('wiki_open_feed')
          .fontSize(12)
          .padding({ left: 10, right: 10, top: 6, bottom: 6 })
          .onClick(() => {
            const ev: Record<string, Object> = { 'name': 'openFeed' };
            this.dispatchUi(ev, 'ui: openFeed');
          })
        Text(`${this.activityName.length > 0 ? this.activityName : 'closed'} · ${this.selectedTab} · ${this.wikiSiteLanguage}`)
          .fontSize(11)
          .layoutWeight(1)
      }.width('100%')

      if (this.hasSnackbar) {
        Row({ space: 8 }) {
          Text(this.snackbarMessage).fontSize(11).fontColor('#FFFFFF').layoutWeight(1)
          Button(this.snackbarActionLabel)
            .id('snackbar_action_btn')
            .fontSize(12)
            .padding({ left: 10, right: 10, top: 6, bottom: 6 })
            .onClick(() => {
              const ev: Record<string, Object> = { 'name': 'tapSnackbarAction' };
              this.dispatchUi(ev, 'ui: tapSnackbarAction');
            })
        }.width('100%').padding(8).backgroundColor('#323232')
      }

      Scroll() {
        Column({ space: 8 }) {
          if (this.hasSettings) {
            Row({ space: 6 }) {
              Button('← Feed')
                .id('settings_return_to_feed_btn')
                .fontSize(12)
                .padding({ left: 10, right: 10, top: 6, bottom: 6 })
                .onClick(() => {
                  const ev: Record<string, Object> = { 'name': 'returnToFeed' };
                  this.dispatchUi(ev, 'ui: returnToFeed');
                })
              Button('Modules')
                .id('settings_modules_btn')
                .fontSize(12)
                .padding({ left: 10, right: 10, top: 6, bottom: 6 })
                .onClick(() => {
                  const ev: Record<string, Object> = { 'name': 'openForYouModulesSettings' };
                  this.dispatchUi(ev, 'ui: openForYouModulesSettings');
                })
              Button('Feed config')
                .id('settings_feed_config_btn')
                .fontSize(12)
                .padding({ left: 10, right: 10, top: 6, bottom: 6 })
                .onClick(() => {
                  const ev: Record<string, Object> = { 'name': 'openFeedConfiguration' };
                  this.dispatchUi(ev, 'ui: openFeedConfiguration');
                })
            }.width('100%')

            if (this.allOffDialogVisible) {
              Column({ space: 6 }) {
                Text('All For You modules disabled. Keep at least one module?').fontSize(12).width('100%')
                Row({ space: 8 }) {
                  Button('Cancel')
                    .id('settings_all_off_cancel_btn')
                    .fontSize(12)
                    .padding({ left: 10, right: 10, top: 6, bottom: 6 })
                    .onClick(() => {
                      const ev: Record<string, Object> = { 'name': 'cancelAllModulesOff' };
                      this.dispatchUi(ev, 'ui: cancelAllModulesOff');
                    })
                  Button('Confirm')
                    .id('settings_all_off_confirm_btn')
                    .fontSize(12)
                    .padding({ left: 10, right: 10, top: 6, bottom: 6 })
                    .onClick(() => {
                      const ev: Record<string, Object> = { 'name': 'confirmAllModulesOff' };
                      this.dispatchUi(ev, 'ui: confirmAllModulesOff');
                    })
                }.width('100%')
              }.width('100%').padding(10).backgroundColor('#FFF0F0')
            }

            if (this.settingsScreen === 'feedConfiguration') {
              ForEach(this.feedConfigRows, (row: FeedConfigRow) => {
                Button(row.title)
                  .id(`settings_config_${row.cfgType}`)
                  .fontSize(12)
                  .padding({ left: 10, right: 10, top: 6, bottom: 6 })
                  .width('100%')
                  .onClick(() => {
                    if (row.cfgType === 'LOCATION') {
                      const ev: Record<string, Object> = { 'name': 'tapFeedConfigLocation' };
                      this.dispatchUi(ev, 'ui: tapFeedConfigLocation');
                    }
                  })
              }, (row: FeedConfigRow) => row.cfgType)
            } else {
              ForEach(this.settingsModules, (m: SettingsModuleRow) => {
                Button(m.label)
                  .id(`settings_module_toggle_${m.key}`)
                  .fontSize(12)
                  .padding({ left: 10, right: 10, top: 6, bottom: 6 })
                  .width('100%')
                  .onClick(() => {
                    const ev: Record<string, Object> = {
                      'name': 'toggleForYouModule',
                      'moduleKey': m.key,
                      'visible': m.hidden,
                    };
                    this.dispatchUi(ev, `ui: toggleForYouModule ${m.key}`);
                  })
              }, (m: SettingsModuleRow) => `${m.key}:${m.hidden}`)
            }
          } else if (this.activityName.length > 0) {
            Row({ space: 6 }) {
              Button('Refresh')
                .id('feed_refresh_btn')
                .fontSize(12)
                .padding({ left: 10, right: 10, top: 6, bottom: 6 })
                .onClick(() => {
                  const ev: Record<string, Object> = { 'name': 'refreshForYou' };
                  this.dispatchUi(ev, 'ui: refreshForYou');
                })
              Button('Modules Settings')
                .id('feed_modules_settings_btn')
                .fontSize(12)
                .padding({ left: 10, right: 10, top: 6, bottom: 6 })
                .onClick(() => {
                  const ev: Record<string, Object> = { 'name': 'openForYouModulesSettings' };
                  this.dispatchUi(ev, 'ui: openForYouModulesSettings');
                })
            }.width('100%')

            if (this.feedLanguages.length > 0) {
              Row({ space: 6 }) {
                ForEach(this.feedLanguages, (lang: string) => {
                  Button(lang === this.wikiSiteLanguage ? `[${lang}]` : lang)
                    .id(`feed_lang_${lang}`)
                    .fontSize(12)
                    .padding({ left: 10, right: 10, top: 6, bottom: 6 })
                    .onClick(() => {
                      const ev: Record<string, Object> = { 'name': 'selectFeedLanguage', 'language': lang };
                      this.dispatchUi(ev, `ui: selectFeedLanguage ${lang}`);
                    })
                }, (lang: string) => `${lang}:${lang === this.wikiSiteLanguage}`)
              }.width('100%')
            }

            if (this.isInitialLoading) {
              Text('Loading For You...').fontSize(12).width('100%')
            }
            if (this.feedError.length > 0) {
              Text(`Error: ${this.feedError}`).fontSize(12).fontColor('#B00020').width('100%')
            }
            if (this.emptyState.length > 0) {
              Text(`Empty: ${this.emptyState}`).fontSize(12).width('100%')
            }

            ForEach(this.moduleKeys, (key: string) => {
              Column({ space: 6 }) {
                Row({ space: 6 }) {
                  Text(this.moduleTitle(key)).fontSize(13).fontWeight(FontWeight.Medium).layoutWeight(1)
                  Button('Hide')
                    .id(`hide_module_${key}`)
                    .fontSize(12)
                    .padding({ left: 10, right: 10, top: 6, bottom: 6 })
                    .onClick(() => {
                      const ev: Record<string, Object> = { 'name': 'hideModule', 'moduleKey': key };
                      this.dispatchUi(ev, `ui: hideModule ${key}`);
                    })
                }.width('100%')

                if (key === 'PLACES_OF_INTEREST') {
                  if (this.placesMode === 'loading') {
                    Text('Loading places nearby...').fontSize(12).width('100%')
                  } else if (this.placesMode === 'location_prompt') {
                    if (this.placesPromptTitle.length > 0) {
                      Text(this.placesPromptTitle).fontSize(12).width('100%')
                    }
                    Button(this.placesPromptButtonText.length > 0 ? this.placesPromptButtonText : 'Go to Places')
                      .id('places_prompt_cta_btn')
                      .fontSize(12)
                      .padding({ left: 10, right: 10, top: 6, bottom: 6 })
                      .width('100%')
                      .onClick(() => {
                        const ev: Record<string, Object> = { 'name': 'tapPlacesPromptCta' };
                        this.dispatchUi(ev, 'ui: tapPlacesPromptCta');
                      })
                  } else {
                    ForEach(this.placesCards, (card: PlacesCardRow) => {
                      Row({ space: 6 }) {
                        Button(card.label)
                          .id(`places_card_${card.index}`)
                          .fontSize(12)
                          .padding({ left: 10, right: 10, top: 6, bottom: 6 })
                          .layoutWeight(1)
                          .onClick(() => {
                            const ev: Record<string, Object> = { 'name': 'tapPlacesCard', 'index': card.index };
                            this.dispatchUi(ev, `ui: tapPlacesCard ${card.index}`);
                          })
                        Button('Hide')
                          .id(`places_card_hide_${card.index}`)
                          .fontSize(12)
                          .padding({ left: 10, right: 10, top: 6, bottom: 6 })
                          .onClick(() => {
                            const ev: Record<string, Object> = { 'name': 'hidePlacesCard', 'index': card.index };
                            this.dispatchUi(ev, `ui: hidePlacesCard ${card.index}`);
                          })
                      }.width('100%')
                    }, (card: PlacesCardRow) => `${card.index}:${card.label}`)
                  }
                } else if (key === 'GAMES') {
                  if (this.gamesLoading) {
                    Text('Loading games...').fontSize(12).width('100%')
                  }
                  ForEach(this.gameCards, (g: GameCardRow) => {
                    if (g.cardType === 'wikiGame') {
                      Column({ space: 4 }) {
                        Text(g.summary).fontSize(12).width('100%')
                        if (g.event1Text.length > 0) {
                          Button(g.event1Text)
                            .id(`game_event_card_${g.index}_0`)
                            .fontSize(12)
                            .padding({ left: 10, right: 10, top: 6, bottom: 6 })
                            .width('100%')
                            .onClick(() => {
                              const ev: Record<string, Object> = {
                                'name': 'tapGameEventCard',
                                'cardIndex': g.index,
                                'eventIndex': 0,
                              };
                              this.dispatchUi(ev, `ui: tapGameEventCard ${g.index} 0`);
                            })
                        }
                        if (g.event2Text.length > 0) {
                          Button(g.event2Text)
                            .id(`game_event_card_${g.index}_1`)
                            .fontSize(12)
                            .padding({ left: 10, right: 10, top: 6, bottom: 6 })
                            .width('100%')
                            .onClick(() => {
                              const ev: Record<string, Object> = {
                                'name': 'tapGameEventCard',
                                'cardIndex': g.index,
                                'eventIndex': 1,
                              };
                              this.dispatchUi(ev, `ui: tapGameEventCard ${g.index} 1`);
                            })
                        }
                        Row({ space: 6 }) {
                          Button(g.buttonText)
                            .id(`game_action_btn_${g.index}`)
                            .fontSize(12)
                            .padding({ left: 10, right: 10, top: 6, bottom: 6 })
                            .onClick(() => {
                              const ev: Record<string, Object> = { 'name': 'tapGameActionButton', 'cardIndex': g.index };
                              this.dispatchUi(ev, `ui: tapGameActionButton ${g.index}`);
                            })
                          Button('Hide')
                            .id(`game_card_hide_${g.index}`)
                            .fontSize(12)
                            .padding({ left: 10, right: 10, top: 6, bottom: 6 })
                            .onClick(() => {
                              const ev: Record<string, Object> = { 'name': 'hideGameCard', 'index': g.index };
                              this.dispatchUi(ev, `ui: hideGameCard ${g.index}`);
                            })
                        }.width('100%')
                      }.width('100%')
                    } else if (g.cardType === 'gamesPrompt') {
                      Column({ space: 4 }) {
                        if (g.promptTitle.length > 0) {
                          Text(g.promptTitle).fontSize(12).width('100%')
                        }
                        Button(g.promptButtonText)
                          .id('games_hub_prompt_btn')
                          .fontSize(12)
                          .padding({ left: 10, right: 10, top: 6, bottom: 6 })
                          .width('100%')
                          .onClick(() => {
                            const ev: Record<string, Object> = { 'name': 'tapGamesHubPrompt' };
                            this.dispatchUi(ev, 'ui: tapGamesHubPrompt');
                          })
                      }.width('100%')
                    }
                  }, (g: GameCardRow) => `${g.index}:${g.cardType}:${g.summary}:${g.buttonText}:${g.event1Text}:${g.event2Text}`)
                }
              }.width('100%').padding(10).backgroundColor('#F4F6FA')
            }, (key: string) => key)
          } else {
            Text('Feed not opened yet. Tap Open Feed to launch HomeActivity.').fontSize(12).width('100%')
          }
        }.width('100%')
      }.align(Alignment.TopStart).layoutWeight(1).width('100%')
    }.width('100%').height('100%').padding(12)
  }
}
