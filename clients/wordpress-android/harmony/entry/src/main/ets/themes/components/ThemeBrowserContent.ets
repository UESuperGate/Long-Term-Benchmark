import { ThemeRecord } from '../model/ThemeRecord';
import { ThemeBrowserListViewModel } from '../viewmodel/ThemeBrowserListViewModel';

export class ThemeBrowserContentCallbacks {
  onSwipeRefresh: () => Promise<void> = async () => {};
  onThemeDemo: (themeId: string, isCurrent: boolean) => void = () => {};
  onThemeCustomize: (themeId: string | undefined) => void = () => {};
  onThemeDetails: (themeId: string | undefined) => void = () => {};
  onThemeSupport: (themeId: string | undefined) => void = () => {};
  onThemeActivate: (themeId: string) => void = () => {};
}

@ComponentV2
export struct ThemeBrowserContent {
  @Param themes: ThemeRecord[] = [];
  @Param currentThemeId: string = '';
  @Param currentThemeName: string = '';
  @Param planId: number = 0;
  @Param refreshing: boolean = false;
  @Event callbacks: ThemeBrowserContentCallbacks = new ThemeBrowserContentCallbacks();
  @Local private listVm: ThemeBrowserListViewModel = new ThemeBrowserListViewModel();
  @Local private searchText: string = '';

  aboutToAppear(): void {
    void this.listVm.loadImageWidth();
    this.syncFromParent();
  }

  private syncFromParent(): void {
    this.listVm.setThemes(this.themes, this.currentThemeId, this.planId);
    this.listVm.setRefreshing(this.refreshing);
  }

  @Monitor('themes')
  private onThemesChanged(): void {
    this.syncFromParent();
  }

  @Monitor('currentThemeId')
  private onCurrentThemeChanged(): void {
    this.syncFromParent();
  }

  @Monitor('refreshing')
  private onRefreshingChanged(): void {
    this.syncFromParent();
  }

  @Builder
  private currentThemeHeader() {
    Column() {
      Text(this.currentThemeName.length > 0 ? this.currentThemeName : $r('app.string.unknown'))
        .fontSize(18).fontWeight(FontWeight.Medium).width('100%')
      Row({ space: 16 }) {
        Text($r('app.string.customize')).fontSize(14)
          .onClick(() => this.callbacks.onThemeCustomize(this.currentThemeId))
        Text($r('app.string.theme_details')).fontSize(14)
          .onClick(() => this.callbacks.onThemeDetails(this.currentThemeId))
        Text($r('app.string.theme_support')).fontSize(14)
          .onClick(() => this.callbacks.onThemeSupport(this.currentThemeId))
      }.margin({ top: 8 })
    }
    .width('100%').padding(16).backgroundColor($r('app.color.background_default'))
  }

  @Builder
  private themeCard(theme: ThemeRecord, isCurrent: boolean) {
    Column() {
      Image(this.listVm.screenshotFor(theme))
        .width('100%').aspectRatio(0.75).objectFit(ImageFit.Contain)
        .alt(theme.name)
        .backgroundColor($r('app.color.background_default'))
        .borderRadius(4)
      Row() {
        Text(theme.name).fontSize(14).layoutWeight(1).maxLines(1)
        Text('⋮').fontSize(20).padding(8)
          .bindMenu([
            {
              value: $r('app.string.theme_activate'),
              action: () => {
                if (this.listVm.canDirectActivate(theme)) {
                  this.callbacks.onThemeActivate(theme.themeId);
                } else {
                  this.callbacks.onThemeDetails(theme.themeId);
                }
              }
            },
            {
              value: isCurrent ? $r('app.string.customize') : $r('app.string.theme_try_and_customize'),
              action: () => this.callbacks.onThemeCustomize(theme.themeId)
            },
            {
              value: $r('app.string.theme_view'),
              action: () => this.callbacks.onThemeDemo(theme.themeId, isCurrent)
            },
            {
              value: $r('app.string.theme_details'),
              action: () => this.callbacks.onThemeDetails(theme.themeId)
            },
            {
              value: $r('app.string.theme_support'),
              action: () => this.callbacks.onThemeSupport(theme.themeId)
            }
          ])
      }.width('100%').margin({ top: 4 })
    }
    .width('100%')
    .padding(8)
    .onClick(() => {
      if (isCurrent) {
        this.callbacks.onThemeCustomize(theme.themeId);
      } else {
        this.callbacks.onThemeDemo(theme.themeId, false);
      }
    })
    .accessibilityText(theme.name)
  }

  @Builder
  private emptyBody() {
    Column({ space: 8 }) {
      if (this.listVm.listState === 'offline') {
        Text($r('app.string.no_network_title')).fontSize(16)
      } else if (this.listVm.listState === 'no_match') {
        Text($r('app.string.theme_no_search_result_found')).fontSize(16)
      } else {
        Text($r('app.string.themes_empty_list')).fontSize(16)
      }
    }.width('100%').height('100%').justifyContent(FlexAlign.Center).padding(24)
  }

  build() {
    Column() {
      TextInput({ placeholder: $r('app.string.search'), text: this.searchText })
        .width('100%').height(40).margin({ left: 16, right: 16, top: 8 })
        .onChange((v: string) => {
          this.searchText = v;
          this.listVm.onSearchChange(v);
        })
        .onSubmit(() => {
          this.listVm.onSearchSubmit(this.searchText);
        })
      Refresh({ refreshing: this.refreshing || this.listVm.refreshing }) {
        if (this.listVm.listState === 'content' && this.listVm.visibleThemes.length > 0) {
          Scroll() {
            Column() {
              this.currentThemeHeader()
              GridRow({ columns: { sm: 2, md: 3, lg: 4 }, gutter: 8 }) {
                ForEach(this.listVm.visibleThemes, (theme: ThemeRecord) => {
                  GridCol() {
                    this.themeCard(theme, this.listVm.isCurrentTheme(theme.themeId))
                  }
                }, (theme: ThemeRecord) => this.listVm.themeRowKey(theme))
              }.width('100%').padding({ left: 8, right: 8, bottom: 16 })
            }
          }.width('100%').layoutWeight(1)
        } else {
          Column() { this.emptyBody() }.layoutWeight(1).width('100%')
        }
      }
      .onRefreshing(async () => {
        const started = await this.listVm.onPullRefresh(this.callbacks.onSwipeRefresh);
        if (!started) {
          this.listVm.setRefreshing(false);
        }
      })
      .layoutWeight(1).width('100%')
    }.width('100%').height('100%')
  }
}