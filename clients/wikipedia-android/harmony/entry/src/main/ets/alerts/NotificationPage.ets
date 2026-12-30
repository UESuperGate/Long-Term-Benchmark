import { common } from '@kit.AbilityKit'
import { wikiTheme } from '../configuration/WikiTheme'
import { tintFilter } from '../configuration/IconTint'
import { SwipeAction } from '../configuration/components/SwipeAction/SwipeAction'
import { WikiCard } from '../configuration/components/WikiCard/WikiCard'
import { WikiErrorView } from '../configuration/components/WikiErrorView/WikiErrorView'
import { HtmlText } from '../configuration/components/HtmlText/HtmlText'
import { mainShell } from '../launch/MainShell'
import { notificationSettings } from '../configuration/viewmodel/NotificationSettingsPageViewModel'
import { Notice, NoticeLink, NoticePageArgs, NoticeDiffArgs, NoticeTalkArgs } from './model/NotificationPage/Notice'
import { NotificationPageViewModel } from './viewmodel/NotificationPageViewModel'

@Builder
export function NotificationPageBuilder() {
  NotificationPage()
}

@ComponentV2
export struct NotificationPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: NotificationPageViewModel = new NotificationPageViewModel()
  @Local collapse: number = 0

  aboutToAppear(): void {
    mainShell.unreadCount = 0
  }

  aboutToDisappear(): void {
    this.vm.dispose()
  }

  private close(): void {
    if (!this.vm.finishMode()) {
      this.pathStack.pop()
    }
  }

  private preferences(settings: boolean): void {
    this.getUIContext().getFocusController().clearFocus()
    if (settings) notificationSettings.hideReadNotifications = this.vm.filters.hideReadNotifications
    this.pathStack.pushPathByName(settings ? 'NotificationSettingsPage' : 'NotificationFilterPage',
      this.vm.filters, async (info: PopInfo) => {
          if (settings) this.vm.filters.hideReadNotifications = notificationSettings.hideReadNotifications
          if (!settings && info.result === 2) {
          await this.vm.load()
        } else {
          this.vm.applyFilters()
        }
      })
  }

  private open(n: Notice, link: NoticeLink, talk: boolean = false): void {
    if (!link.url) {
      return
    }
    if (link.external || (n.category.startsWith('login-fail') && !talk)) {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext
      context.openLink(link.url).catch(() => {})
    } else if (talk) {
      const topic: NoticeTalkArgs = { title: link.title, goToTopic: link.title.includes('#'), invokeSource: 'NOTIFICATION' }
      this.pathStack.pushPathByName('TalkTopicsPage', topic)
    } else if (link.revision > 0) {
      const diff: NoticeDiffArgs = { articleTitle: link.title, pageId: -1, revisionFrom: -1,
        revisionTo: link.revision, invokeSource: 'DIFF_ACTIVITY' }
      this.pathStack.pushPathByName('ArticleEditDetailsPage', diff)
    } else {
      const page: NoticePageArgs = { title: link.title, 'org.wikipedia.history.historyentry': {
        title: link.title, source: 25 } }
      this.pathStack.pushPathByName('PagePage', page)
    }
  }

  private async mark(items: Notice[], unread: boolean, undo: boolean = false): Promise<void> {
    if (!this.vm.online) {
      this.getUIContext().getPromptAction().showToast({ message: $r('app.string.notifications_offline_disable_message') })
    }
    await this.vm.mark(items, unread, !undo)
  }

  private choose(n: Notice): void {
    if (this.vm.selection.length) {
      this.vm.toggle(n)
    } else {
      if (this.vm.online) {
        this.vm.mark([n], false, false)
      }
      if (n.primary) {
        this.open(n, n.primary)
      }
    }
  }

  private color(n: Notice): Resource {
    if (n.kind().code === 'login-fail' || n.kind().code === 'reverted') {
      return wikiTheme.mode === 1 || wikiTheme.mode === 2 ? $r('app.color.red500') : $r('app.color.red700')
    }
    return wikiTheme.progressive
  }

  @Builder
  icon(src: Resource, tint: ResourceColor, size: number = 48) {
    Image(src).supportSvg2(true).colorFilter(tintFilter(tint)).width(size).height(size)
      .padding((size - 24) / 2).objectFit(ImageFit.Contain)
  }

  @Builder
  menuRow(image: Resource, label: ResourceStr, action: () => void, accent?: Resource) {
    MenuItem() {
      Row({ space: 16 }) {
        this.icon(image, accent ?? wikiTheme.secondary, 24)
        Text(label).fontSize(16).fontColor(accent ?? wikiTheme.primary).layoutWeight(1)
      }.padding({ left: 16, right: 16, top: 13, bottom: 13 }).width('100%')
    }.onClick(action)
  }

  @Builder
  topMenu() {
    Menu() {
      if (this.vm.count > 0) {
        this.menuRow($r('app.media.ic_mark_all_as_read_white_24dp'), $r('app.string.notifications_mark_all_as_read'),
          () => { this.mark(this.vm.filtered.filter((n: Notice) => n.unread), false) })
      }
      this.menuRow($r('app.media.ic_settings_black_24dp'), $r('app.string.notifications_prefs'),
        () => { this.preferences(true) })
    }.backgroundColor(wikiTheme.paper).borderRadius(4)
  }

  @Builder
  linkRow(n: Notice, link: NoticeLink, primary: boolean) {
    // BUILDER-STATIC: A new list row and menu are created for each changed link or category.
    this.menuRow(link.image(primary ? n.kind().icon : $r('app.media.ic_arrow_forward_black_24dp')),
      (link.tooltip || link.label).replace(/<[^>]+>/g, ''), () => { this.open(n, link) },
      primary ? this.color(n) : undefined)
  }

  @Builder
  actions(n: Notice) {
    Menu() {
      if (n.primary) {
        this.linkRow(n, n.primary, true)
      }
      if (n.secondary.length) {
        this.linkRow(n, n.secondary[0], false)
        if (n.secondary[0].userPage) {
          this.menuRow($r('app.media.ic_notification_thanks'),
            $r('app.string.notifications_menu_user_talk_page', n.secondary[0].label),
            () => { this.open(n, n.secondary[0], true) })
        }
      }
      if (n.secondary.length > 1) {
        this.linkRow(n, n.secondary[1], false)
      }
      this.menuRow(n.unread ? $r('app.media.ic_outline_markunread_24') : $r('app.media.ic_outline_drafts_24'),
        n.unread ? $r('app.string.notifications_menu_mark_as_read') : $r('app.string.notifications_menu_mark_as_unread'),
        () => { this.mark([n], !n.unread) })
    }.backgroundColor(wikiTheme.paper).constraintSize({ minWidth: 180 }).borderRadius(12)
  }

  @Builder
  filterButton() {
    if (this.vm.excluded > 0) {
      Text(this.vm.excluded.toString()).fontColor(wikiTheme.progressive).fontSize(14).fontWeight(FontWeight.Bold)
        .margin({ right: this.vm.search ? 6 : 0 })
    }
    Image($r('app.media.ic_baseline_tune_24')).supportSvg2(true)
      .colorFilter(tintFilter(this.vm.excluded ? wikiTheme.progressive : wikiTheme.primary))
      .width(48).height(48).padding(12).accessibilityText($r('app.string.notifications_search_bar_filter_hint'))
          .accessibilityDescription($r('app.string.notifications_search_bar_filter_hint'))
      .onClick(() => { this.preferences(false) })
  }

  @Builder
  bar() {
    Row() {
      Image($r('app.media.ic_arrow_back_black_24dp')).width(48).height(48).padding(12).supportSvg2(true)
        .colorFilter(tintFilter(wikiTheme.primary)).accessibilityText($r('app.string.nav_item_back'))
          .accessibilityDescription($r('app.string.nav_item_back'))
        .onClick(() => { this.close() })
      if (this.vm.search) {
        TextInput({ text: this.vm.query, placeholder: $r('app.string.notifications_search') })
          .fontSize(16).fontColor(wikiTheme.primary).placeholderColor(wikiTheme.secondary)
          .backgroundColor(Color.Transparent).layoutWeight(1).enterKeyType(EnterKeyType.Search)
          .cancelButton({ style: CancelButtonStyle.INPUT }).onChange((s: string) => { this.vm.updateQuery(s) })
          .id('notificationQuery').onAppear(() => {
            this.getUIContext().getFocusController().requestFocus('notificationQuery')
          })
        this.filterButton()
      } else if (this.vm.selection.length) {
        Text(this.vm.selection.length.toString()).fontSize(20).fontColor(wikiTheme.primary).layoutWeight(1)
        Image(this.vm.selection[0].unread ? $r('app.media.ic_outline_drafts_24') : $r('app.media.ic_outline_markunread_24'))
          .width(48).height(48).padding(12).supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary))
          .accessibilityText(this.vm.selection[0].unread ? $r('app.string.notifications_menu_mark_as_read') :
            $r('app.string.notifications_mark_unread'))
          .accessibilityDescription(this.vm.selection[0].unread ? $r('app.string.notifications_menu_mark_as_read') :
            $r('app.string.notifications_mark_unread'))
          .onClick(() => { this.mark(this.vm.selection, !this.vm.selection[0].unread) })
        Image(this.vm.checkedAll ? $r('app.media.ic_deselect_all') : $r('app.media.ic_outline_library_add_check_24'))
          .width(48).height(48).padding(12).supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary))
          .accessibilityText(this.vm.checkedAll ? $r('app.string.notifications_menu_uncheck_all') :
            $r('app.string.notifications_menu_check_all'))
          .accessibilityDescription(this.vm.checkedAll ? $r('app.string.notifications_menu_uncheck_all') :
            $r('app.string.notifications_menu_check_all')).onClick(() => { this.vm.selectAll() })
      } else {
        Text($r('app.string.notifications_activity_title')).layoutWeight(1).fontSize(20).fontWeight(FontWeight.Medium)
          .fontColor(wikiTheme.primary).margin({ left: 16 }).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        Image($r('app.media.ic_more_vert_white_24dp')).width(48).height(48).padding(12).supportSvg2(true)
          .colorFilter(tintFilter(wikiTheme.primary)).accessibilityText($r('app.string.nav_item_more'))
          .accessibilityDescription($r('app.string.nav_item_more'))
          .bindMenu(this.topMenu)
      }
    }.width('100%').height(56).padding({ left: 4 })
      .margin({ top: this.vm.search || this.vm.selection.length ? 0 : -this.collapse })
  }

  @Builder
  tab(index: number, label: Resource) {
    Text() {
      Span(label)
      if ((index === 0 ? this.vm.count : this.vm.mentions) > 0) {
        Span(' ')
        Span($r('app.string.notifications_tab_filter_unread', (index === 0 ? this.vm.count : this.vm.mentions).toString()))
      }
    }.layoutWeight(1).height(48).textAlign(TextAlign.Center).fontSize(16).fontWeight(FontWeight.Medium)
      .fontColor(this.vm.tab === index ? wikiTheme.progressive : wikiTheme.placeholder)
      .border({ width: { bottom: this.vm.tab === index ? 2 : 1 },
        color: this.vm.tab === index ? wikiTheme.progressive : wikiTheme.border })
      .onClick(() => {
        this.vm.finishMode()
        this.vm.tab = index
        void this.vm.reloadLocal()
      })
  }

  @Builder
  searchCard() {
    Row() {
      WikiCard({ hasBorder: true, shape: 22, elevation: 0, containerColor: wikiTheme.background,
        action: () => { this.vm.search = true } }) {
        Row() {
          this.icon($r('app.media.ic_search_white_24dp'), wikiTheme.placeholder)
          Text($r('app.string.notifications_search_bar_hint')).fontSize(14).fontColor(wikiTheme.secondary).layoutWeight(1)
          this.filterButton()
        }.width('100%')
      }
    }.padding(16).width('100%')
  }

  @Builder
  highlighted(value: string) {
    ForEach(this.vm.segments(value), (part: string, index: number) => {
      if (index % 2 === 1) {
        Span(part).fontWeight(FontWeight.Bold).fontColor($r('app.color.black')).textBackgroundStyle({ color: Color.Yellow })
      } else {
        Span(part)
      }
    }, (part: string, index: number) => index + ':' + part)
  }

  @Builder
  detail(value: string, bold: boolean) {
    Text() {
      this.highlighted(value)
    }.fontSize(14).lineHeight(24).fontWeight(bold ? FontWeight.Bold : FontWeight.Normal)
      .fontColor(wikiTheme.primary).maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis }).margin({ top: 8 })
  }

  @Builder
  source(n: Notice) {
    Row({ space: 8 }) {
      if (n.wiki === 'commons' || n.wiki === 'wikidata') {
        this.icon(n.wiki === 'commons' ? $r('app.media.ic_commons_logo') : $r('app.media.ic_wikidata_logo'),
          wikiTheme.primary, 24)
      } else if (n.validLanguage) {
        Text(n.wiki.toUpperCase()).width(24).height(24).fontWeight(FontWeight.Bold).textAlign(TextAlign.Center)
          .fontColor(wikiTheme.primary).minFontSize(1).maxFontSize(10).maxLines(1)
          .border({ width: 1.5, radius: 4, color: wikiTheme.primary })
      }
      Text() {
        this.highlighted(n.source)
      }.fontSize(14).fontColor(wikiTheme.primary).flexShrink(1)
      if (n.primary?.external) {
        Image($r('app.media.ic_open_in_new_black_24px')).supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary))
          .width(16).height(16)
      }
    }.margin({ top: 12 })
  }

  @Builder
  notice(n: Notice) {
    Row({ space: 14 }) {
      if (this.vm.selection.includes(n)) {
        Image($r('app.media.ic_check_black_24dp')).supportSvg2(true).colorFilter(tintFilter($r('app.color.white')))
          .width(24).height(24).borderRadius(12).backgroundColor($r('app.color.blue600'))
      } else {
        Image(n.kind().icon).width(24).height(24).supportSvg2(true)
          .colorFilter(tintFilter(n.unread ? this.color(n) : wikiTheme.placeholder))
      }
      Column() {
        Row() {
          Text() {
            if (n.secondary.length) {
              this.highlighted(n.secondary[0].label)
            } else {
              Span(n.kind().label)
            }
          }.fontSize(16).lineHeight(24).fontWeight(n.unread ? FontWeight.Bold : FontWeight.Normal)
            .fontColor(this.vm.selection.includes(n) && (wikiTheme.mode === 1 || wikiTheme.mode === 2) ? $r('app.color.white') :
              n.unread ? this.color(n) : wikiTheme.primary).layoutWeight(1).margin({ right: 8 })
          Text(n.timeLabel).fontSize(14).fontColor(n.unread ? wikiTheme.primary : wikiTheme.inactive)
          Image($r('app.media.ic_more_vert_white_24dp')).width(48).height(48).padding(12)
            .margin({ left: -8, right: -16, top: -12, bottom: -12 }).supportSvg2(true)
            .colorFilter(tintFilter(n.unread ? wikiTheme.primary : wikiTheme.inactive))
            .accessibilityText($r('app.string.nav_item_more'))
          .accessibilityDescription($r('app.string.nav_item_more')).bindMenu(this.actions(n))
        }.width('100%')
        this.detail(n.header, n.unread)
        if (n.body.trim().length) {
          this.detail(n.body, false)
        }
        if (n.source) {
          this.source(n)
        }
      }.layoutWeight(1).alignItems(HorizontalAlign.Start)
    }.alignItems(VerticalAlign.Top).width('100%').padding(16).direction(n.rtl ? Direction.Rtl : Direction.Ltr)
      .backgroundColor(this.vm.selection.includes(n) ? wikiTheme.background : wikiTheme.paper)
      .border({ width: { bottom: 0.5 }, color: wikiTheme.border })
      .gesture(GestureGroup(GestureMode.Exclusive,
        LongPressGesture().onAction(() => {
          if (!this.vm.search && !this.vm.selection.length) {
            this.vm.toggle(n)
          }
        }),
        TapGesture().onAction(() => { this.choose(n) })
      ))
  }

  @Builder
  swipe(n: Notice) {
    SwipeAction({ swipeColor: wikiTheme.progressive, swipeIconAndTextFromTag: true,
      swipeIcon: n.unread ? $r('app.media.ic_outline_drafts_24') : $r('app.media.ic_outline_email_24'),
      text: n.unread ? $r('app.string.notifications_swipe_action_read') : $r('app.string.notifications_swipe_action_unread'),
      onSwipe: () => { this.mark([n], !n.unread) } })
  }

  private emptySearch(): string {
    const manager = this.getUIContext().getHostContext()!.resourceManager
    const count = manager.getPluralStringValueSync($r('app.plural.notifications_number_of_filters').id,
      this.vm.excluded)
    return manager.getStringSync($r('app.string.notifications_empty_search_message').id, '<a href="#">' + count + '</a>')
  }

  @Builder
  empty() {
    if (this.vm.excluded) {
      Column({ space: 24 }) {
        Image($r('app.media.ic_empty_state_illustration')).width(160).height(148).objectFit(ImageFit.Contain)
        HtmlText({ text: this.emptySearch(), style: { size: 16 }, lineHeight: 24, textAlign: TextAlign.Center,
          linkInteractionListener: () => { this.preferences(false) } })
      }.width('100%')
    } else if (!this.vm.search) {
      Column() {
        Image($r('app.media.ic_notifications_empty')).width(160).height(160).objectFit(ImageFit.Contain)
        Text($r('app.string.notifications_empty_message')).fontSize(16).lineHeight(24).textAlign(TextAlign.Center)
          .fontColor(wikiTheme.primary).margin({ top: 8, bottom: 8 })
      }.width('100%').hitTestBehavior(HitTestMode.Transparent)
    }
  }

  @Builder
  list() {
    List() {
      if (!this.vm.search && !this.vm.selection.length) {
        ListItem() {
          this.searchCard()
        }
      }
      if (this.vm.search && !this.vm.filtered.length) {
        ListItem() {
          Text($r('app.string.search_results_count_zero')).fontSize(16).fontWeight(FontWeight.Medium)
            .fontColor(wikiTheme.primary).margin({ top: 24, left: 24 })
        }
      }
      ForEach(this.vm.filtered, (n: Notice) => {
        ListItem() {
          this.notice(n)
        }.swipeAction({
          start: { builder: () => { this.swipe(n) }, onAction: () => { this.mark([n], !n.unread) } },
          end: { builder: () => { this.swipe(n) }, onAction: () => { this.mark([n], !n.unread) } }
        })
      }, (n: Notice) => JSON.stringify(n) + ':' + this.vm.selection.includes(n) + ':' + this.vm.query)
    }.width('100%').height('100%').onReachEnd(async () => { await this.vm.more() })
      .onDidScroll((offset: number) => {
        if (!this.vm.search && !this.vm.selection.length) {
          this.collapse = Math.min(56, Math.max(0, this.collapse + offset))
        }
      })
  }

  @Builder
  snackbar() {
    Row({ space: 16 }) {
      Text(this.vm.undoUnread ?
        $r('app.plural.notifications_mark_as_unread_plural', this.vm.undoItems.length, this.vm.undoItems.length) :
        $r('app.plural.notifications_mark_as_read_plural', this.vm.undoItems.length, this.vm.undoItems.length))
        .layoutWeight(1).fontSize(14).fontColor(wikiTheme.paper)
      Text($r('app.string.notification_archive_undo')).fontSize(14).fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.blue300')).onClick(() => {
          this.mark(this.vm.undoItems, !this.vm.undoUnread, true)
          this.vm.undoItems = []
        })
    }.padding(16).backgroundColor(wikiTheme.primary).borderRadius(4).margin(8)
  }

  build() {
    NavDestination() {
      Column() {
        this.bar()
        if (!this.vm.loading && !this.vm.error && !this.vm.search && !this.vm.selection.length) {
          Row() {
            this.tab(0, $r('app.string.notifications_tab_filter_all'))
            this.tab(1, $r('app.string.notifications_tab_filter_mentions'))
          }.width('100%')
        }
        Stack({ alignContent: Alignment.Bottom }) {
          // REFRESH-REENTRY: Only this pull callback calls load(true), initial loads never set refreshing.
          Refresh({ refreshing: this.vm.refreshing }) {
            Stack() {
              if (this.vm.loading) {
                LoadingProgress().width(48).height(48).color(wikiTheme.progressive).margin(16)
              } else if (this.vm.error) {
                WikiErrorView({ errorType: this.vm.error, retryClickListener: async () => { await this.vm.load() },
                  backClickListener: () => { this.close() } })
              } else {
                this.list()
                if (!this.vm.filtered.length) {
                  this.empty()
                }
              }
            }.width('100%').height('100%')
          }.onRefreshing(async () => { await this.vm.load(true) }).width('100%').height('100%')
          if (this.vm.undoItems.length) {
            this.snackbar()
          }
        }.width('100%').layoutWeight(1)
      }.width('100%').height('100%').clip(true)
    }.hideTitleBar(true).backgroundColor(wikiTheme.paper)
      .onReady(async (ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack
        await this.vm.load(false, this.getUIContext().getHostContext()!)
      })
      .onBackPressed(() => this.vm.finishMode())
  }
}
