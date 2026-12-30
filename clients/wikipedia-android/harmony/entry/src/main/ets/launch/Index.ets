import { NotificationButtonView } from '../configuration/components/NotificationButtonView/NotificationButtonView'
import { MainPage } from './MainPage'
import { mainShell } from './MainShell'
import { tintFilter } from '../configuration/IconTint'
import { wikiTheme } from '../configuration/WikiTheme'
import { preferences } from '@kit.ArkData'
import { common } from '@kit.AbilityKit'
import { i18n } from '@kit.LocalizationKit'
import { SettingsStore } from '../configuration/model/SettingsStore'
import { MediaWikiService } from '../shared/MediaWikiService'
import { AuthClient } from '../identity/model/AuthClient'
import { EventPlatform } from '../telemetry/EventPlatform'

@Entry
@ComponentV2
struct Index {
  pathStack: NavPathStack = new NavPathStack()
  private labels: Resource[] = [$r('app.string.home'), $r('app.string.nav_item_saved'),
    $r('app.string.nav_item_search'), $r('app.string.nav_item_activity'), $r('app.string.nav_item_more')]
  private icons: Resource[] = [$r('app.media.ic_home_filled_24dp'), $r('app.media.ic_bookmark_border_white_24dp'),
    $r('app.media.ic_search_white_24dp'), $r('app.media.outline_activity_24'), $r('app.media.ic_menu_white_24dp')]
  private prefs?: preferences.Preferences

  aboutToAppear(): void {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext
    MediaWikiService.bindContext(context)
    mainShell.openTabs(context)
    EventPlatform.open(context)
    AuthClient.bindContext(context).then(() => {
      mainShell.accountName = MediaWikiService.sessionUserName()
    }).catch(() => { mainShell.accountName = '' })
    mainShell.forYou = SettingsStore.readString(context, 'exploreFeedPreferenceSelection', 'COMMUNITY') === 'PERSONALIZED'
    mainShell.gamesSupported = ['en', 'de', 'fr', 'es', 'pt', 'ru', 'ar', 'tr', 'zh']
      .includes(i18n.System.getSystemLanguage().split('-')[0])
    this.prefs = preferences.getPreferencesSync(context,
      { name: 'wiki_launch' })
    mainShell.activityIntro = !SettingsStore.readBoolean(context, 'activityTabOnboardingShown', false) &&
      !this.prefs.getSync('activity_seen', false)
    mainShell.activityDot = mainShell.activityIntro
    mainShell.savedDot = !this.prefs.getSync('saved_seen', false)
    if (SettingsStore.readBoolean(context, 'initialOnboardingEnabled', true)) {
      this.pathStack.pushPathByName('InitialOnboardingPage', null, (info: PopInfo) => {
        if (info.result === false) {
          this.pathStack.pushPathByName('PersonalizationPage', null, () => this.showFeedUpdatePrompt())
        }
      }, false)
    } else {
      this.showFeedUpdatePrompt()
    }
  }

  private showFeedUpdatePrompt(): void {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext
    if (!SettingsStore.readBoolean(context, 'initialOnboardingEnabled', false) &&
      !SettingsStore.readBoolean(context, 'exploreFeedUpdatePromptShown', false)) {
      this.pathStack.pushPathByName('ExploreFeedUpdatePromptPage', null)
    }
  }

  private seen(key: string): void {
    this.prefs?.putSync(key, true)
    this.prefs?.flush()
  }

  private choose(index: number): void {
    if (index === 4) {
      mainShell.showMore = true
    } else if (index === 2 && mainShell.tab === 2) {
      this.pathStack.pushPathByName('SearchPage', null)
    } else if (index === 3 && mainShell.activityIntro) {
      mainShell.activityDot = false
      this.pathStack.pushPathByName('ActivityTabOnboardingPage', null, (info: PopInfo) => {
        if (info.result !== true) {
          mainShell.activityIntro = !SettingsStore.readBoolean(
            this.getUIContext().getHostContext() as common.UIAbilityContext, 'activityTabOnboardingShown', false)
          mainShell.activityDot = mainShell.activityIntro
          return
        }
        mainShell.activityIntro = false
        this.seen('activity_seen')
        mainShell.tab = 3
      })
    } else {
      if (index === 1) {
        mainShell.savedDot = false
        this.seen('saved_seen')
      }
      mainShell.tab = index
    }
  }

  private color(index: number): Resource {
    if (mainShell.forYou && mainShell.tab === 0) {
      return index === 0 ? $r('app.color.blue300') : $r('app.color.gray400')
    }
    return mainShell.tab === index ? wikiTheme.progressive : wikiTheme.placeholder
  }

  @Builder
  menuRow(label: ResourceStr, icon: Resource, route: string) {
    Row({ space: 16 }) {
      Image(icon).width(24).height(24).supportSvg2(true).colorFilter(tintFilter(wikiTheme.secondary))
      Text(label).fontSize(16).fontColor(route === 'LoginPage' ? wikiTheme.progressive : wikiTheme.primary)
    }.padding({ left: 20, right: 20 }).width('100%').height(48)
    .onClick(() => {
      mainShell.showMore = false
      if (route === 'DonateDialog') {
        mainShell.select(route)
      } else {
        this.pathStack.pushPathByName(route, mainShell.accountName ? mainShell.accountName : null)
      }
    })
  }

  @Builder
  moreMenu() {
    Scroll() {
      Column() {
        if (mainShell.accountName && !mainShell.temporary) {
          this.menuRow(mainShell.accountName, $r('app.media.ic_baseline_person_24'), 'PagePage')
        } else {
          this.menuRow($r('app.string.main_drawer_login'), $r('app.media.ic_login_24px'), 'LoginPage')
        }
        Divider().color(wikiTheme.border)
        if (mainShell.accountName) {
          if (mainShell.temporary) {
            Row({ space: 16 }) {
              Image($r('app.media.ic_temp_account')).width(24).height(24)
              Text(mainShell.accountName).fontSize(16).fontColor(wikiTheme.secondary)
            }.padding({ left: 20, right: 20 }).width('100%').height(48)
          }
          this.menuRow($r('app.string.user_contrib_menu_label'), $r('app.media.ic_icon_user_contributions_ooui'), 'UserContribListPage')
          this.menuRow($r('app.string.suggested_edits_activity_title'), $r('app.media.outline_edit_24'), 'SuggestedEditsTasksPage')
          this.menuRow($r('app.string.talk_title'), $r('app.media.ic_user_talk'), 'TalkTopicsPage')
          if (!mainShell.temporary) {
            this.menuRow($r('app.string.watchlist_title'), $r('app.media.watchlist'), 'WatchlistPage')
          }
        }
        if (mainShell.gamesSupported) {
          this.menuRow($r('app.string.games_hub_activity_title'), $r('app.media.ic_esports_24'), 'GamesHubPage')
        }
        this.menuRow($r('app.string.places_title'), $r('app.media.baseline_location_on_24'), 'PlacesPage')
        this.menuRow($r('app.string.settings_item_preferences'), $r('app.media.ic_settings_black_24dp'), 'SettingsPage')
        this.menuRow($r('app.string.nav_item_donate'), $r('app.media.ic_heart_24'), 'DonateDialog')
      }.padding({ bottom: 16 }).width('100%')
    }
  }

  @Builder
  listButton(icon: Resource, label: Resource, command: string) {
    Image(icon).width(44).height(48).padding({ left: 10, right: 10, top: 12, bottom: 12 })
      .supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary)).accessibilityText(label)
      .accessibilityDescription(label).onClick(() => {
        mainShell.listAction = mainShell.listAction === command ? '' : command
      })
  }

  @Builder
  wikiToolbar() {
    Row() {
      Text(this.labels[mainShell.tab]).fontSize(20).fontWeight(FontWeight.Medium).fontColor(wikiTheme.primary)
        .layoutWeight(1).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
      if (mainShell.tab === 1) {
        if (mainShell.allArticles) {
          this.listButton($r('app.media.ic_filter_list_24'), $r('app.string.reading_lists_filter_content_description'), 'filter')
        }
        this.listButton($r('app.media.outline_search_24'), $r('app.string.filter_hint_filter_my_lists_and_articles'), 'search')
      }
      if (mainShell.tabCount > 0) {
        Text(mainShell.tabCount.toString()).fontSize(12).fontColor(wikiTheme.primary).textAlign(TextAlign.Center)
          .width(22).height(22).border({ width: 2, color: wikiTheme.primary, radius: 4 }).margin(12)
          .accessibilityDescription($r('app.string.menu_page_show_tabs')).onClick(() => {
            if (mainShell.tabCount === 1) {
              this.pathStack.pushPathByName('PagePage', null)
            } else {
              this.pathStack.pushPathByName('TabPage', null)
            }
          })
      }
      if (mainShell.accountName) {
        NotificationButtonView({ unreadCount: mainShell.unreadCount, action: () => {
          this.pathStack.pushPathByName('NotificationPage', null)
        } })
      }
      if (mainShell.tab === 1) {
        this.listButton($r('app.media.ic_more_vert_white_24dp'), $r('app.string.menu_feed_overflow_label'), 'overflow')
      }
    }.height(56).width('100%').padding({ left: 16, right: 4 })
      .background(wikiTheme.paper, { ignoresLayoutSafeAreaEdges: [LayoutSafeAreaEdge.TOP] })
  }

  build() {
    Navigation(this.pathStack) {
      Column() {
        if (mainShell.tab !== 0 && mainShell.toolbarVisible) {
          this.wikiToolbar()
        }
        Column() {
          MainPage({ tab: mainShell.tab, onNavigate: (name: string) => mainShell.select(name) })
        }.width('100%').layoutWeight(1)
        if (mainShell.visible) {
          Divider().strokeWidth(0.5).color(wikiTheme.border)
          Row() {
            ForEach(this.labels, (label: Resource, index: number) => {
              Column({ space: 4 }) {
                Stack({ alignContent: Alignment.TopEnd }) {
                  Image(index === 1 && mainShell.tab === 1 ? $r('app.media.ic_bookmark_white_24dp') :
                    index === 2 && mainShell.tab === 2 ? $r('app.media.search_bold') : this.icons[index])
                    .width(24).height(24).supportSvg2(true).colorFilter(tintFilter(this.color(index)))
                  if ((index === 1 && mainShell.savedDot) || (index === 3 && mainShell.activityDot)) {
                    Circle().width(8).height(8).fill($r('app.color.red700')).hitTestBehavior(HitTestMode.None)
                  }
                }
                Text(label).fontSize(12).fontColor(this.color(index)).maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
              }.layoutWeight(1).height(56).justifyContent(FlexAlign.Center).onClick(() => this.choose(index))
            }, (label: Resource) => label.id.toString())
          }.width('100%').background(mainShell.forYou && mainShell.tab === 0 ? $r('app.color.black') : wikiTheme.paper,
            { ignoresLayoutSafeAreaEdges: [LayoutSafeAreaEdge.BOTTOM] })
        }
      }.width('100%').height('100%').backgroundColor(wikiTheme.paper)
      .bindSheet(mainShell.showMore, this.moreMenu(), {
        height: SheetSize.FIT_CONTENT, showClose: false, backgroundColor: wikiTheme.paper,
        onDisappear: () => { mainShell.showMore = false }
      })
    }.mode(NavigationMode.Stack).hideTitleBar(true).hideToolBar(true)
  }
}
