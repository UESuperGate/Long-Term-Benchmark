import { RoutePayload } from '../launch/RoutePayload'
import { common, ConfigurationConstant } from '@kit.AbilityKit'
import { MediaWikiService } from '../shared/MediaWikiService'
import { wikiTheme } from '../configuration/WikiTheme'
import { tintFilter } from '../configuration/IconTint'
import { WikiCard } from '../configuration/components/WikiCard/WikiCard'
import { HtmlText } from '../configuration/components/HtmlText/HtmlText'
import { ThankDialogContent } from '../configuration/components/ThankDialogContent/ThankDialogContent'
import { HistorySeparator } from '../configuration/components/HistorySeparator/HistorySeparator'
import { ItemListProgress } from '../configuration/components/ItemListProgress/ItemListProgress'
import { NotificationButtonView } from '../configuration/components/NotificationButtonView/NotificationButtonView'
import { mainShell } from '../launch/MainShell'
import { SuggestedEditsRecentEditsPageViewModel } from './viewmodel/SuggestedEditsRecentEditsPageViewModel'
import { RecentChange, PatrolFilterResult, HighlightPart } from './model/SuggestedEditsRecentEditsPage/RecentChange'
import { UserInformationDialog } from './components/UserInformationDialog/UserInformationDialog'

@Builder
export function SuggestedEditsRecentEditsPageBuilder() {
  SuggestedEditsRecentEditsPage()
}

@ComponentV2
export struct SuggestedEditsRecentEditsPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: SuggestedEditsRecentEditsPageViewModel = new SuggestedEditsRecentEditsPageViewModel()
  @Local showUserInformation: boolean = false
  @Local thanking: boolean = false
  private scroller: Scroller = new Scroller()
  private dragging: boolean = false

  aboutToDisappear(): void {
    this.vm.cancel()
  }

  private openFilter(): void {
    this.pathStack.pushPathByName('SuggestedEditsRecentEditsFilterPage', undefined, (info: PopInfo) => {
      if (info.result === -1) this.vm.applyFilter(this.getUIContext().getHostContext() as common.UIAbilityContext)
      this.scroller.scrollEdge(Edge.Top)
    })
  }

  private openExternal(report: boolean): void {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext
    const manager = context.resourceManager
    let uri = manager.getStringSync($r('app.string.android_app_edit_help_url').id)
    if (report) {
      const subject = manager.getStringSync($r('app.string.email_report_patroller_tasks_subject').id)
      const body = manager.getStringSync($r('app.string.email_report_patroller_tasks_body').id)
      uri = 'mailto:' + manager.getStringSync($r('app.string.support_email').id) +
        '?subject=' + encodeURIComponent(subject) + '&body=' + encodeURIComponent(body)
    }
    context.startAbility({ action: 'ohos.want.action.viewData', uri: uri }).catch(() => {
      console.warn('No handler for patrol feedback')
    })
  }

  private tags(item: RecentChange): string {
    const manager = this.getUIContext().getHostContext()!.resourceManager
    return manager.getStringSync($r('app.string.patroller_tasks_edits_list_card_tags_text').id,
      item.joinedTags || manager.getStringSync($r('app.string.patroller_tasks_edits_list_card_tags_text_none').id))
  }

  private emptyMessage(): string {
    const manager = this.getUIContext().getHostContext()!.resourceManager
    const count = manager.getPluralStringValueSync($r('app.plural.patroller_tasks_filters_number_of_filters').id,
      this.vm.filters)
    return manager.getStringSync($r('app.string.patroller_tasks_filters_empty_search_message').id,
      '<a href="#">' + count + '</a>')
  }

  @Builder
  icon(source: Resource, color: ResourceColor) {
    Image(source).supportSvg2(true).colorFilter(tintFilter(color)).width(24).height(24)
  }

  @Builder
  menuRow(icon: Resource, title: Resource) {
    Row({ space: 16 }) {
      this.icon(icon, wikiTheme.secondary)
      Text(title).fontSize(16).fontColor(wikiTheme.primary).layoutWeight(1)
    }.width('100%').constraintSize({ minHeight: 48 }).padding({ left: 16, right: 16 })
  }

  @Builder
  overflow() {
    Menu() {
      MenuItem() {
        this.menuRow($r('app.media.ic_manage_template'), $r('app.string.talk_warn_saved_messages'))
      }.onClick(() => {
        this.pathStack.pushPathByName('TalkTemplatesPage', {
          title: 'User:' + mainShell.accountName, templateManagement: true
        } as RoutePayload)
      })
      MenuItem() {
        this.menuRow($r('app.media.ic_report_flag'), $r('app.string.patroller_tasks_overflow_report'))
      }.onClick(() => this.openExternal(true))
      MenuItem() {
        this.menuRow($r('app.media.ic_info_outline_black_24dp'), $r('app.string.patroller_tasks_overflow_learn'))
      }.onClick(() => this.openExternal(false))
    }.width(280).backgroundColor(wikiTheme.paper).borderRadius(4)
  }

  @Builder
  userMenu(item: RecentChange) {
    Menu() {
      if (!item.anon) {
        MenuItem() {
          this.menuRow($r('app.media.ic_user_avatar'), $r('app.string.menu_option_view_user_profile'))
        }.onClick(() => {
          this.pathStack.pushPathByName('PagePage', { title: 'User:' + item.user, newTab: true } as RoutePayload)
        })
      }
      MenuItem() {
        this.menuRow($r('app.media.ic_user_talk'), $r('app.string.menu_option_view_user_talk'))
      }.onClick(() => {
        this.pathStack.pushPathByName('TalkTopicsPage', {
          title: 'User talk:' + item.user, invokeSource: 'SUGGESTED_EDITS_RECENT_EDITS'
        } as RoutePayload)
      })
      if (!item.anon) {
        MenuItem() {
          this.menuRow($r('app.media.ic_user_information'),
            $r('app.string.patroller_tasks_edits_list_card_overflow_user_information'))
        }.onClick(() => {
          this.vm.selected = item
          // OVERLAY: UserInformationDialog
          this.showUserInformation = true
        })
      }
      MenuItem() {
        this.menuRow($r('app.media.ic_icon_user_contributions_ooui'), $r('app.string.menu_option_view_user_contributions'))
      }.onClick(() => this.pathStack.pushPathByName('UserContribListPage', { userName: item.user } as RoutePayload))
      if (!item.anon && (mainShell.accountName.length > 0 || !!MediaWikiService.sessionUserName())) {
        MenuItem() {
          this.menuRow($r('app.media.ic_heart_24'), $r('app.string.thank_label'))
        }.onClick(() => {
          this.vm.selected = item
          this.thanking = true
        })
      }
    }.width(280).backgroundColor(wikiTheme.paper).borderRadius(4)
  }

  @Builder
  filters() {
    if (this.vm.filters > 0) {
      Text(this.vm.filters.toString()).fontSize(14).fontWeight(FontWeight.Bold)
        .fontColor(wikiTheme.progressive).margin({ right: this.vm.searching ? 6 : 0 })
    }
    Row() {
      Image($r('app.media.ic_baseline_tune_24')).width(24).height(24).supportSvg2(true)
        .colorFilter(tintFilter(this.vm.filters ? wikiTheme.progressive : wikiTheme.primary))
    }.padding(12).accessibilityText($r('app.string.page_edit_history_filter_by')).accessibilityDescription($r('app.string.page_edit_history_filter_by')).onClick(() => this.openFilter())
  }

  @Builder
  renderToolbar() {
    Row() {
      Row() {
        this.icon($r('app.media.ic_arrow_back_black_24dp'), wikiTheme.primary)
      }.padding(12).accessibilityText($r('app.string.search_back_button_content_description')).accessibilityDescription($r('app.string.search_back_button_content_description')).onClick(() => {
        if (!this.vm.closeSearch()) {
          this.pathStack.pop()
        }
      })
      if (this.vm.searching) {
        TextInput({ text: this.vm.query, placeholder: $r('app.string.patroller_tasks_edits_list_search_hint') })
          .layoutWeight(1).backgroundColor(Color.Transparent).fontSize(16).fontColor(wikiTheme.primary)
          .placeholderColor(wikiTheme.secondary).enterKeyType(EnterKeyType.Search)
          .cancelButton({ style: CancelButtonStyle.INPUT, icon: { src: $r('app.media.ic_close_black_24dp'),
            size: 24, color: wikiTheme.placeholder } })
          .id('patrolSearch').onAppear(() => {
            this.getUIContext().getFocusController().requestFocus('patrolSearch')
          })
          .onChange((value: string) => {
            this.vm.search(value)
            this.scroller.scrollEdge(Edge.Top)
          })
        this.filters()
      } else {
        Text($r('app.string.suggested_edits_edit_patrol')).layoutWeight(1).fontSize(20)
          .fontWeight(FontWeight.Medium).fontColor(wikiTheme.primary).margin({ left: 16 })
          .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        if (mainShell.accountName.length > 0) {
          NotificationButtonView({ unreadCount: mainShell.unreadCount,
            action: () => this.pathStack.pushPathByName('NotificationPage', undefined) })
        }
        Row() {
          this.icon($r('app.media.ic_more_vert_white_24dp'), wikiTheme.primary)
        }.padding(12).accessibilityText($r('app.string.nav_item_more')).accessibilityDescription($r('app.string.nav_item_more')).bindMenu(this.overflow())
      }
    }.width('100%').height(56).padding({ left: 4, right: 4 }).backgroundColor(wikiTheme.paper)
  }

  @Builder
  searchContent() {
    Row() {
      Row() {
        this.icon($r('app.media.ic_search_white_24dp'), wikiTheme.placeholder)
      }.padding(12)
      Text($r('app.string.page_edit_history_search_or_filter_edits_hint')).layoutWeight(1)
        .fontSize(14).fontColor(wikiTheme.secondary)
      this.filters()
    }.width('100%').constraintSize({ minHeight: 48 })
  }

  @Builder
  emptyContent() {
    Column() {
      Text($r('app.string.search_results_count_zero')).width('100%').fontSize(16).lineHeight(24)
        .fontWeight(FontWeight.Medium).fontColor(wikiTheme.primary)
      Image($r('app.media.ic_empty_edits_message')).width(160).height(148).objectFit(ImageFit.Contain)
        .margin({ top: 72, bottom: 24 })
      HtmlText({ text: this.emptyMessage(), style: { size: 16 }, lineHeight: 24, textAlign: TextAlign.Center,
        linkInteractionListener: () => this.openFilter() })
    }.width('100%').padding(16)
  }

  @Builder
  marked(value: string, color: ResourceColor, weight: FontWeight, lines: number, italic: boolean) {
    Text() {
      ForEach(this.vm.parts(value), (part: HighlightPart) => {
        Span(part.text).fontColor(part.matched ? Color.Black : color)
          .fontWeight(part.matched ? FontWeight.Bold : weight)
          .textBackgroundStyle({ color: part.matched ? Color.Yellow : Color.Transparent })
      }, (part: HighlightPart, index: number) => index.toString() + JSON.stringify(part))
    }.fontSize(16).lineHeight(lines === 2 ? 24 : 20).maxLines(lines)
      .fontStyle(italic ? FontStyle.Italic : FontStyle.Normal).textOverflow({ overflow: TextOverflow.Ellipsis })
  }

  @Builder
  cardContent(item: RecentChange) {
    Column() {
      Row() {
        Column() {
          this.marked(item.title, wikiTheme.primary, FontWeight.Bold, 2147483647, false)
        }.layoutWeight(1).alignItems(HorizontalAlign.Start)
        this.marked(item.time, wikiTheme.secondary, FontWeight.Normal, 1, false)
      }.width('100%').alignItems(VerticalAlign.Top).margin({ bottom: 6 })
      if (item.parsedComment.length > 0) {
        HtmlText({ text: item.parsedComment, style: { size: 16 }, lineHeight: 24, maxLines: 4,
          color: wikiTheme.primary, linkStyle: wikiTheme.secondary })
      } else {
        Text($r('app.string.page_edit_history_comment_placeholder')).fontSize(16).lineHeight(24)
          .fontStyle(FontStyle.Italic).fontColor(wikiTheme.secondary).maxLines(4)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      Column() {
        // BUILDER-STATIC: immutable row and localized format, rebuilt by the list key when tags or query change.
        this.marked(this.tags(item), item.joinedTags ? wikiTheme.primary : wikiTheme.secondary,
          FontWeight.Normal, 2, !item.joinedTags)
      }.margin({ top: 6, bottom: 4 })
      Row({ space: 12 }) {
        Row({ space: 8 }) {
          this.icon(item.anon ? $r('app.media.ic_anonymous_ooui') : $r('app.media.ic_user_avatar'), wikiTheme.progressive)
          this.marked(item.user, wikiTheme.progressive, FontWeight.Medium, 1, false)
        }.constraintSize({ maxWidth: 220 }).height(40).borderRadius(20).padding({ left: 16, right: 16 })
          .backgroundColor(wikiTheme.background).flexShrink(1)
          .accessibilityText($r('app.string.talk_user_title', item.user)).accessibilityDescription($r('app.string.talk_user_title', item.user)).bindMenu(this.userMenu(item))
        Text($r('app.plural.edit_diff_bytes', Math.abs(item.diff), item.diff > 0 ? '+' + item.diff : item.diff.toString()))
          .fontColor(this.diffColor(item.diff)).fontSize(16).fontWeight(FontWeight.Medium).padding({ top: 8, bottom: 8 })
      }.height(48).width('100%')
    }.width('100%').alignItems(HorizontalAlign.Start).padding({ left: 16, right: 16, top: 16, bottom: 10 })
  }

  private diffColor(diff: number): ResourceColor {
    const dark = wikiTheme.followSystem ?
      this.getUIContext().getHostContext()?.resourceManager.getConfigurationSync().colorMode === 0 :
      wikiTheme.mode === 1 || wikiTheme.mode === 2
    if (diff === 0) {
      return wikiTheme.secondary
    }
    if (diff > 0) {
      return dark ? $r('app.color.green600') : $r('app.color.green700')
    }
    return dark ? $r('app.color.red500') : $r('app.color.red700')
  }

  @Builder
  list() {
    List({ scroller: this.scroller }) {
      if (!this.vm.searching) {
        ListItem() {
          WikiCard({ hasBorder: true, elevation: 0, shape: 22, containerColor: wikiTheme.background,
            content: () => { this.searchContent() }, action: () => { this.vm.searching = true } })
        }.padding(16)
        if (this.vm.loading || this.vm.error) {
          ListItem() {
            ItemListProgress({ loading: this.vm.loading, error: this.vm.error, onRetry: () => this.vm.load() })
          }
        }
      }
      ForEach(this.vm.rows, (item: RecentChange, index: number) => {
        ListItem() {
          Column() {
            if (index === 0 || this.vm.rows[index - 1]?.date !== item.date) {
              HistorySeparator({ date: item.date })
            }
            Column() {
              WikiCard({ hasBorder: true, content: () => { this.cardContent(item) }, action: () => {
                this.pathStack.pushPathByName('SuggestionsPage', {
                  intentAction: 'VANDALISM_PATROL', candidates: this.vm.candidates(item), langCode: this.vm.langCode
                } as RoutePayload)
              } })
            }.width('100%').padding({ left: 16, right: 16, top: 8, bottom: 8 })
          }.width('100%')
        }
      }, (item: RecentChange, index: number) => index.toString() + JSON.stringify(item) + this.vm.query)
      if (this.vm.appending || this.vm.appendError) {
        ListItem() {
          ItemListProgress({ loading: this.vm.appending, error: this.vm.appendError, onRetry: () => this.vm.load(true) })
        }
      } else if (!this.vm.loading && !this.vm.error && this.vm.rows.length === 0) {
        ListItem() {
          this.emptyContent()
        }
      }
    }.width('100%').height('100%').onReachEnd(() => {
      if (!this.vm.appendError && !this.vm.error) {
        this.vm.load(true)
      }
    })
  }

  @Builder
  thanksDialog() {
    Stack() {
      Row().width('100%').height('100%').backgroundColor($r('app.color.black_30'))
        .onClick(() => { this.thanking = false })
      Column() {
        ThankDialogContent()
        Row({ space: 16 }) {
          Text($r('app.string.thank_dialog_negative_button_text')).fontSize(14).fontColor(wikiTheme.progressive)
            .padding(8).onClick(() => { this.thanking = false })
          Text($r('app.string.thank_dialog_positive_button_text')).fontSize(14).fontColor(wikiTheme.progressive)
            .padding(8).onClick(async () => {
              this.thanking = false
              if (!this.vm.selected) return
              try {
                await this.vm.thank(this.vm.selected)
                this.getUIContext().getPromptAction().showToast({
                  message: $r('app.string.thank_success_message', this.vm.selected.user)
                })
              } catch {
                this.getUIContext().getPromptAction().showToast({ message: $r('app.string.error_network_error') })
              }
            })
        }.width('100%').justifyContent(FlexAlign.End).padding({ right: 16, bottom: 16 })
      }.width('calc(100% - 48vp)').constraintSize({ maxWidth: 560 }).backgroundColor(wikiTheme.paper)
        .borderRadius(28)
    }.width('100%').height('100%')
  }

  build() {
    NavDestination() {
      Stack() {
        Column() {
          this.renderToolbar()
          Refresh({ refreshing: this.vm.refreshing }) {
            this.list()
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
                this.vm.load(false, true)
              }
            })
        }.width('100%').height('100%')
        if (this.thanking) {
          this.thanksDialog()
        }
      }.width('100%').height('100%')
      .bindSheet(this.showUserInformation, this.userSheet(), {
        showClose: false, backgroundColor: wikiTheme.paper,
        onDisappear: () => { this.showUserInformation = false }
      })
    }.hideTitleBar(true).backgroundColor(wikiTheme.paper)
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
      MediaWikiService.bindContext(this.getUIContext().getHostContext() as common.UIAbilityContext)
      this.vm.applyFilter(this.getUIContext().getHostContext() as common.UIAbilityContext)
    })
    .onShown(() => {
      if (this.vm.firstVisit(this.getUIContext().getHostContext() as common.UIAbilityContext)) {
        this.pathStack.pushPathByName('SuggestedEditsRecentEditsOnboardingPage', undefined, (info: PopInfo) => {
          if (info.result === true) this.vm.load()
        })
      }
    })
    .onBackPressed(() => {
      if (this.showUserInformation) {
        this.showUserInformation = false
        return true
      }
      if (this.thanking) {
        this.thanking = false
        return true
      }
      return this.vm.closeSearch()
    })
  }

  @Builder
  private userSheet() {
    if (this.vm.selected) {
      UserInformationDialog({ info: { username: this.vm.selected.user,
        editCount: 0, registrationDate: '' }, state: 'loading',
        onDismiss: () => { this.showUserInformation = false } })
    }
  }
}
