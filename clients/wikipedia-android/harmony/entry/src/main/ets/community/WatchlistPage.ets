import { RoutePayload } from '../launch/RoutePayload'
import { wikiTheme } from '../configuration/WikiTheme'
import { tintFilter } from '../configuration/IconTint'
import { HtmlText } from '../configuration/components/HtmlText/HtmlText'
import { WikiCard } from '../configuration/components/WikiCard/WikiCard'
import { NotificationButtonView } from '../configuration/components/NotificationButtonView/NotificationButtonView'
import { WikiErrorView } from '../configuration/components/WikiErrorView/WikiErrorView'
import { mainShell } from '../launch/MainShell'
import { WatchlistPageViewModel } from './viewmodel/WatchlistPageViewModel'
import { WatchlistItem } from './model/WatchlistPage/WatchlistItem'
import { UserTalkPopupHelperDialog } from './components/UserTalkPopupHelperDialog/UserTalkPopupHelperDialog'
import { EditDetailsRepository } from './model/ArticleEditDetailsPage/EditDetailsRepository'

interface ProfileHistory { title: string; source: number }
interface ProfileRoute { title: string; wikiSite?: string; 'org.wikipedia.load_in_new_tab': boolean; 'org.wikipedia.history.historyentry': ProfileHistory }


@Builder
export function WatchlistPageBuilder() {
  WatchlistPage()
}

@ComponentV2
export struct WatchlistPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: WatchlistPageViewModel = new WatchlistPageViewModel()
  private dragging: boolean = false
  // STATE-UNREAD: Step 5 passes the selected revision to UserTalkPopupHelperDialog.
  @Local selected?: WatchlistItem
  // STATE-UNREAD: Step 5 binds the shared popup visibility to this flag.
  @Local showUserTalk: boolean = false

  @Builder
  private userTalkSheet() {
    if (this.selected) {
      UserTalkPopupHelperDialog({ pageTitle: { wikiSite: this.selected.language,
        text: `User:${this.selected.user}`, displayText: this.selected.user },
        revisionId: this.selected.revid, pageId: this.selected.pageId,
        mode: 'menu', showProfile: !this.selected.isAnon,
        showThank: !!mainShell.accountName && !this.selected.isAnon && this.selected.revid > 0,
        onProfile: () => this.pathStack.pushPathByName('PagePage', {
          title: `User:${this.selected?.user}`, wikiSite: this.selected?.language,
          'org.wikipedia.load_in_new_tab': true,
          'org.wikipedia.history.historyentry': { title: `User:${this.selected?.user}`, source: 32 }
        } as ProfileRoute),
        onTalk: () => this.pathStack.pushPathByName('TalkTopicsPage', {
          title: `User talk:${this.selected?.user}`, invokeSource: 'WATCHLIST_ACTIVITY'
        } as RoutePayload),
        onContributions: () => this.pathStack.pushPathByName('UserContribListPage', {
          userName: this.selected?.user
        } as RoutePayload),
        onSendThanks: async () => {
          this.showUserTalk = false
          if (!this.selected || !mainShell.accountName) return
          try {
            await EditDetailsRepository.write(this.getUIContext().getHostContext()!, this.selected.language,
              'thank', 'csrf', new Map<string, string>([['rev', String(this.selected.revid)]]))
            this.getUIContext().getPromptAction().showToast({ message: $r('app.string.thank_success_message', this.selected.user) })
          } catch (error) { console.error('Unable to send thanks', error) }
        }, onCancel: () => { this.showUserTalk = false },
        onDismiss: () => { this.showUserTalk = false } })
    }
  }

  private reload(pull: boolean = false): void {
    this.vm.reload(this.getUIContext().getHostContext()!, pull, () => this.pathStack.pop(), !pull)
  }

  private filter(): void {
    this.getUIContext().getFocusController().clearFocus()
    this.pathStack.pushPathByName('WatchlistFilterPage', undefined, () => {
      if (this.vm.searching) {
        this.vm.update(this.vm.query)
      } else {
        this.reload()
      }
    })
  }

  private openEdit(item: WatchlistItem): void {
    if (!item.logtype) {
      const articleTitle: RoutePayload = { text: item.title, wikiSite: item.language }
      const args: RoutePayload = {
        articleTitle: articleTitle, pageId: item.pageId,
        revisionFrom: -1, revisionTo: item.revid, invokeSource: 'WATCHLIST_ACTIVITY'
      }
      this.pathStack.pushPathByName('ArticleEditDetailsPage', args)
    }
  }

  private message(): string {
    const manager = this.getUIContext().getHostContext()!.resourceManager
    const count = manager.getPluralStringValueSync($r('app.plural.watchlist_number_of_filters').id,
      this.vm.filterCount)
    return manager.getStringSync($r('app.string.watchlist_empty_search_message').id, '<a href="#">' + count + '</a>')
  }

  @Builder
  filterButton() {
    if (this.vm.filterCount > 0) {
      Text(this.vm.filterCount.toString()).fontSize(14).fontWeight(FontWeight.Bold)
        .fontColor(wikiTheme.progressive).margin({ right: this.vm.searching ? 6 : 0 })
    }
    Image($r('app.media.ic_baseline_tune_24')).width(48).height(48).padding(12).supportSvg2(true)
      .colorFilter(tintFilter(this.vm.filterCount > 0 ? wikiTheme.progressive : wikiTheme.primary))
      .accessibilityText($r('app.string.watchlist_search_bar_filter_hint'))
      .accessibilityDescription($r('app.string.watchlist_search_bar_filter_hint')).onClick(() => this.filter())
  }

  @Builder
  renderToolbar() {
    Row() {
      Image($r('app.media.ic_arrow_back_black_24dp')).width(48).height(48).padding(12)
        .supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary)).matchTextDirection(true)
        .onClick(() => {
          if (!this.vm.closeSearch()) {
            this.pathStack.pop()
          }
        })
      if (this.vm.searching) {
        TextInput({ text: this.vm.query, placeholder: $r('app.string.watchlist_search') })
          .layoutWeight(1).backgroundColor(Color.Transparent).fontColor(wikiTheme.primary)
          .placeholderColor(wikiTheme.secondary).cancelButton({ style: CancelButtonStyle.INPUT })
          .enterKeyType(EnterKeyType.Search).id('watchlistInput')
          .onAppear(() => this.getUIContext().getFocusController().requestFocus('watchlistInput'))
          .onChange((value: string) => this.vm.update(value))
        this.filterButton()
      } else {
        Text($r('app.string.watchlist_title')).layoutWeight(1).fontSize(20).fontWeight(FontWeight.Medium)
          .fontColor(wikiTheme.primary).padding({ left: 16 }).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        if (mainShell.accountName.length > 0) {
          NotificationButtonView({ unreadCount: mainShell.unreadCount,
            action: () => this.pathStack.pushPathByName('NotificationPage', undefined) })
            .accessibilityText($r('app.string.notifications_activity_title'))
            .accessibilityDescription($r('app.string.notifications_activity_title'))
        }
      }
    }.width('100%').height(56).padding({ left: 4, right: 4 })
      .background(wikiTheme.paper, { ignoresLayoutSafeAreaEdges: [LayoutSafeAreaEdge.TOP] })
  }

  @Builder
  searchBar() {
    WikiCard({ hasBorder: true, shape: 22, elevation: 0, containerColor: wikiTheme.background,
      action: () => { this.vm.searching = true } }) {
      Row() {
        Image($r('app.media.ic_search_white_24dp')).width(48).height(48).padding(12)
          .supportSvg2(true).colorFilter(tintFilter(wikiTheme.placeholder))
        Text($r('app.string.watchlist_search_bar_hint')).layoutWeight(1).fontSize(14).fontColor(wikiTheme.secondary)
        this.filterButton()
      }.width('100%')
    }
  }

  @Builder
  empty() {
    Column() {
      Image($r('app.media.ic_oojs_watchlist')).width(120).height(120).supportSvg2(true)
        .colorFilter(tintFilter(wikiTheme.placeholder)).hitTestBehavior(HitTestMode.None)
      if (this.vm.filterCount > 0) {
        HtmlText({ text: this.message(), style: { size: 16 }, lineHeight: 24, textAlign: TextAlign.Center,
          linkInteractionListener: () => this.filter() }).margin({ top: 24 })
      } else {
        Text($r('app.string.watchlist_empty')).fontSize(16).lineHeight(24).fontColor(wikiTheme.primary)
          .width('100%').textAlign(TextAlign.Center).margin({ top: 8, bottom: 8 })
      }
    }.width('100%').hitTestBehavior(HitTestMode.Transparent)
  }

  @Builder
  highlighted(value: string, color: ResourceColor, lines: number, bold: boolean) {
    Text() {
      ForEach(this.vm.parts(value), (part: string, index: number) => {
        if (index % 2 === 1) {
          Span(part).fontWeight(FontWeight.Bold).fontColor($r('app.color.black')).textBackgroundStyle({ color: Color.Yellow })
        } else {
          Span(part)
        }
      }, (part: string, index: number) => index.toString() + part)
    }.fontSize(16).fontWeight(bold ? FontWeight.Bold : FontWeight.Normal).fontColor(color)
      .lineHeight(24).maxLines(lines).textOverflow({ overflow: TextOverflow.Ellipsis }).flexShrink(1)
  }

  @Builder
  difference(delta: number) {
    Text($r('app.plural.edit_diff_bytes', Math.abs(delta), delta > 0 ? '+' + delta : delta.toString()))
      .fontSize(16).fontWeight(FontWeight.Medium)
      .fontColor(delta === 0 ? wikiTheme.secondary : delta > 0 ? $r('app.color.green600') : $r('app.color.red500'))
  }

  @Builder
  logLabel(kind: string) {
    Image(kind === 'move' ? $r('app.media.ic_info_outline_black_24dp') :
      kind === 'protect' ? $r('app.media.ic_baseline_lock_24') : $r('app.media.ic_delete_white_24dp'))
      .width(24).height(24).supportSvg2(true).colorFilter(tintFilter(wikiTheme.border))
    Text(kind === 'move' ? $r('app.string.watchlist_page_moved') : kind === 'protect' ?
      $r('app.string.watchlist_page_protected') : $r('app.string.watchlist_page_deleted'))
      .fontColor(wikiTheme.border).fontSize(16)
  }

  @Builder
  card(item: WatchlistItem) {
    WikiCard({ hasBorder: true, action: () => this.openEdit(item) }) {
      Column() {
        Row() {
          Row() {
            this.highlighted(item.title, wikiTheme.primary, 2147483647, true)
          }.layoutWeight(1)
          if (this.vm.languages.length > 1) {
            Text(item.language.toUpperCase()).width(24).height(24).minFontSize(1).maxFontSize(10).maxLines(1)
              .textAlign(TextAlign.Center).fontColor(wikiTheme.secondary).margin({ left: 4, right: 4 })
              .border({ width: 1, color: wikiTheme.secondary })
          }
          Text(new Date(item.timestamp).toLocaleTimeString(undefined, { hour: '2-digit', minute: '2-digit' }))
            .fontSize(16).fontColor(wikiTheme.secondary)
        }.alignItems(VerticalAlign.Top).width('100%').margin({ bottom: 6 })
        if (item.logtype && !['move', 'protect', 'delete'].includes(item.logtype)) {
          this.highlighted(item.logdisplay.replace(/<[^>]*>/g, ''), wikiTheme.primary, 4, false)
        } else if (!item.parsedComment) {
          Text($r('app.string.page_edit_history_comment_placeholder')).fontSize(16).lineHeight(24)
            .fontStyle(FontStyle.Italic).fontColor(wikiTheme.secondary)
        } else if (this.vm.query.trim()) {
          this.highlighted(item.parsedComment.replace(/<[^>]*>/g, ''), wikiTheme.primary, 4, false)
        } else {
          HtmlText({ text: item.parsedComment, maxLines: 4, style: { size: 16 }, lineHeight: 24,
            linkStyle: wikiTheme.secondary })
        }
        Row({ space: 12 }) {
          Row({ space: 8 }) {
            Image(item.isAnon ? $r('app.media.ic_anonymous_ooui') : $r('app.media.ic_user_avatar'))
              .width(24).height(24).supportSvg2(true).colorFilter(tintFilter(wikiTheme.progressive))
            this.highlighted(item.user, wikiTheme.progressive, 1, false)
          }.constraintSize({ maxWidth: 220 }).height(40).padding({ left: 16, right: 16 }).flexShrink(1)
            .borderRadius(20).backgroundColor(wikiTheme.background)
            .accessibilityText($r('app.string.talk_user_title', item.user))
            .accessibilityDescription($r('app.string.talk_user_title', item.user))
            .onClick(() => {
              this.selected = item
              // OVERLAY: UserTalkPopupHelperDialog
              this.showUserTalk = true
            })
          if (!item.logtype) {
            this.difference(item.newlen - item.oldlen)
          } else if (['move', 'protect', 'delete'].includes(item.logtype)) {
            this.logLabel(item.logtype)
          }
        }.height(48).margin({ top: 4 })
      }.width('100%').alignItems(HorizontalAlign.Start).padding({ top: 16, left: 16, right: 16, bottom: 10 })
    }
  }

  @Builder
  contentList() {
    List() {
      if (!this.vm.searching) {
        ListItem() {
          this.searchBar()
        }
      }
      ForEach(this.vm.rows, (item: WatchlistItem, index: number) => {
        ListItem() {
          Column() {
            if (this.vm.firstOfDay(index)) {
              Text(new Date(item.timestamp).toLocaleDateString(undefined, { year: 'numeric', month: 'short', day: 'numeric' }))
                .fontSize(16).lineHeight(24).fontColor(wikiTheme.primary).margin({ top: 24, bottom: 4 })
            }
            this.card(item)
          }.width('100%').alignItems(HorizontalAlign.Start)
        }
      }, (item: WatchlistItem, index: number) =>
        JSON.stringify(item) + ':' + index + ':' + this.vm.query + ':' + this.vm.languages.length +
        ':' + this.vm.firstOfDay(index))
    }.width('100%').height('100%').padding({ left: 16, right: 16 })
  }

  build() {
    NavDestination() {
      Column() {
        this.renderToolbar()
        Refresh({ refreshing: this.vm.refreshing }) {
          Stack({ alignContent: Alignment.Center }) {
            if (this.vm.loading) {
              if (!this.vm.refreshing) {
                LoadingProgress().width(48).height(48).color(wikiTheme.progressive)
              }
            } else if (this.vm.error) {
              WikiErrorView({ errorType: this.vm.error, retryClickListener: () => this.reload() })
            } else {
              this.contentList()
              if (this.vm.rows.length === 0 && (this.vm.filterCount > 0 || !this.vm.searching)) {
                this.empty()
              }
              if (this.vm.rows.length === 0 && this.vm.searching) {
                Column() {
                  Text($r('app.string.search_results_count_zero')).fontSize(16).fontWeight(FontWeight.Medium)
                    .fontColor(wikiTheme.primary).lineHeight(24).hitTestBehavior(HitTestMode.None)
                }.width('100%').height('100%').alignItems(HorizontalAlign.Start).padding({ left: 24, top: 24 })
                  .hitTestBehavior(HitTestMode.Transparent)
              }
            }
          }.width('100%').height('100%')
        }.layoutWeight(1).width('100%')
          .onStateChange((status: RefreshStatus) => {
            if (status === RefreshStatus.Drag || status === RefreshStatus.OverDrag) {
              this.dragging = true
            } else if (status === RefreshStatus.Inactive || status === RefreshStatus.Done) {
              this.dragging = false
            }
          })
          .onRefreshing(() => {
            if (this.dragging) {
              this.dragging = false
              this.reload(true)
            }
          })
      }.width('100%').height('100%')
      .bindSheet(this.showUserTalk, this.userTalkSheet(), {
        showClose: false, backgroundColor: wikiTheme.paper,
        onDisappear: () => { this.showUserTalk = false }
      })
    }.hideTitleBar(true).backgroundColor(wikiTheme.paper)
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack
        this.reload()
      })
      .onBackPressed(() => this.vm.closeSearch())
  }
}
