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

/** Screen entry for Wikipedia base (r/50590): renders interactive For You feed and settings controls. */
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
    return key;
  }

  private configTitle(cfgType: string): string {
    if (cfgType === 'INTERESTS') {
      return 'Your interests';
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
      Text('Wikipedia For You (base)').fontSize(16).fontWeight(FontWeight.Bold).width('100%')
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
