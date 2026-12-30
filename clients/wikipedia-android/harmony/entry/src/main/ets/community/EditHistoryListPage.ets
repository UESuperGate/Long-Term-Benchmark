import { RoutePayload } from '../launch/RoutePayload'
import { wikiTheme } from '../configuration/WikiTheme'
import { tintFilter } from '../configuration/IconTint'
import { HistorySeparator } from '../configuration/components/HistorySeparator/HistorySeparator'
import { ItemListProgress } from '../configuration/components/ItemListProgress/ItemListProgress'
import { EditHistoryRevision } from './model/EditHistoryListPage/EditHistoryRevision'
import { EditHistoryListPageViewModel } from './viewmodel/EditHistoryListPageViewModel'
import { UserTalkPopupHelperDialog } from './components/UserTalkPopupHelperDialog/UserTalkPopupHelperDialog'

interface EditHistoryPageTitle {
  text?: string
  displayText?: string
  prefixedText?: string
  languageCode?: string
}

interface EditHistoryListArgs {
  pageTitle?: EditHistoryPageTitle | string
}

interface EditHistoryFilterOption {
  value: string
  label: ResourceStr
  icon?: string
}

@Builder
export function EditHistoryListPageBuilder() {
  EditHistoryListPage()
}

@ComponentV2
export struct EditHistoryListPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: EditHistoryListPageViewModel = new EditHistoryListPageViewModel()
  @Local filterVisible: boolean = false
  @Local showScrolledTitle: boolean = false
  @Local compareWarning: boolean = false
  @Local userDragging: boolean = false
  @Local selectedUser: string = ''
  @Local selectedRevision: number = 0
  @Local selectedAnon: boolean = false

  @Builder
  private userPopupSheet() {
    UserTalkPopupHelperDialog({ pageTitle: { wikiSite: this.vm.languageCode, text: this.selectedUser },
      revisionId: this.selectedRevision, pageId: this.vm.stats?.pageId ?? 0,
      mode: 'menu', showThank: !this.selectedAnon && this.selectedRevision > 0,
      onDismiss: () => { this.selectedUser = '' },
      onProfile: () => this.pathStack.pushPathByName('PagePage', {
        pageTitle: `User:${this.selectedUser}`, source: 'SOURCE_EDIT_HISTORY' } as RoutePayload),
      onTalk: () => this.pathStack.pushPathByName('TalkTopicsPage', {
        pageTitle: `User talk:${this.selectedUser}`, invokeSource: 'EDIT_HISTORY_ACTIVITY' } as RoutePayload),
      onContributions: () => this.pathStack.pushPathByName('UserContribListPage', {
        userName: this.selectedUser, languageCode: this.vm.languageCode } as RoutePayload) })
  }

  private openDetails(revisionId: number, fromRevId: number = -1): void {
    this.pathStack.pushPathByName('ArticleEditDetailsPage', {
      pageTitle: this.vm.pageTitle,
      pageId: this.vm.stats?.pageId ?? -1,
      revisionTo: revisionId,
      revisionFrom: fromRevId
    } as RoutePayload)
  }

  private openArticle(): void {
    this.pathStack.pushPathByName('PagePage', { pageTitle: this.vm.pageTitle, source: 'SOURCE_EDIT_HISTORY' } as RoutePayload)
  }

  private selectRevision(row: EditHistoryRevision): void {
    if (!this.vm.toggleRevision(row.revId)) this.compareWarning = true
    else this.compareWarning = false
  }

  private onBack(): void {
    if (this.filterVisible) { this.filterVisible = false; return }
    if (this.vm.searchActive) { this.vm.searchActive = false; this.vm.currentQuery = ''; return }
    if (this.vm.comparing) { this.vm.toggleCompare(); return }
    this.pathStack.pop()
  }

  @Builder
  private renderToolbar() {
    Row() {
      Image($r('app.media.ic_arrow_back_black_24dp')).width(48).height(48).padding(12)
        .supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary)).onClick(() => this.onBack())
      if (this.vm.searchActive) {
        TextInput({ text: this.vm.currentQuery, placeholder: $r('app.string.page_edit_history_search_or_filter_edits_hint') })
          .layoutWeight(1).backgroundColor(wikiTheme.paper).fontColor(wikiTheme.primary)
          .onChange((value: string) => { this.vm.currentQuery = value })
        Image($r('app.media.ic_baseline_tune_24')).width(48).height(48).padding(12)
          .supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary))
          .onClick(() => { this.filterVisible = true })
      } else {
        if (this.showScrolledTitle) {
          Text($r('app.string.page_edit_history_activity_title', this.vm.pageTitle)).fontSize(20)
            .fontColor(wikiTheme.primary).layoutWeight(1).maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        } else { Blank().layoutWeight(1) }
        Text(this.vm.comparing ? $r('app.string.custom_date_picker_dialog_cancel_button_text') : $r('app.string.revision_compare_button'))
          .fontSize(14).fontColor(wikiTheme.progressive).padding({ left: 12, right: 16, top: 12, bottom: 12 })
          .onClick(() => this.vm.toggleCompare())
      }
    }.width('100%').height(56).alignItems(VerticalAlign.Center).backgroundColor(wikiTheme.paper)
  }

  @Builder
  private statsHeader() {
    Row() {
      Column() {
        Text($r('app.string.page_edit_history_activity_title', this.vm.pageTitle)).fontSize(24)
          .fontWeight(FontWeight.Bold).fontColor(wikiTheme.primary).lineHeight(28)
          .onClick(() => this.openArticle())
        if (this.vm.stats) {
          Text($r('app.plural.page_edit_history_article_edits_since_year', this.vm.stats.allEdits, this.vm.stats.allEdits, this.vm.stats.createdYear))
            .fontSize(16).fontWeight(FontWeight.Medium).fontColor($r('app.color.green600'))
            .margin({ top: 16 })
        }
      }.width('60%').alignItems(HorizontalAlign.Start).padding({ right: 8 })
      Column() {
        if (this.vm.stats) {
          Row({ space: 2 }) {
            ForEach(this.vm.stats.metrics, (metric: number, index: number) => {
              Column().width(4).height(Math.max(2, Math.min(132, metric))).backgroundColor(wikiTheme.progressive)
            }, (metric: number, index: number) => index.toString() + '|' + metric.toString())
          }.height('100%').alignItems(VerticalAlign.Bottom)
        }
      }.width('40%').height(140).backgroundColor(wikiTheme.border)
    }.width('100%').padding({ left: 16, right: 16, top: 16, bottom: 16 })
  }

  @Builder
  private searchCard() {
    Row() {
      Image($r('app.media.ic_search_white_24dp')).width(48).height(48).padding(12)
        .supportSvg2(true).colorFilter(tintFilter(wikiTheme.placeholder))
      Text($r('app.string.page_edit_history_search_or_filter_edits_hint'))
        .fontSize(14).fontColor(wikiTheme.secondary).layoutWeight(1)
        .onClick(() => { this.vm.searchActive = true })
      if (this.vm.filterType.length > 0) {
        Text('1').fontSize(14).fontWeight(FontWeight.Bold).fontColor(wikiTheme.progressive)
      }
      if (this.vm.stats) {
        Image($r('app.media.ic_baseline_tune_24')).width(48).height(48).padding(12)
          .supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary))
          .onClick(() => { this.filterVisible = true })
      }
    }.width('100%').height(48).margin({ top: 16, bottom: 16 })
      .backgroundColor(wikiTheme.background).borderRadius(22).onClick(() => { this.vm.searchActive = true })
  }

  @Builder
  private revisionRow(row: EditHistoryRevision) {
    Row() {
      if (this.vm.comparing) {
        Image(this.vm.selectedState(row.revId) >= 2 ? $r('app.media.ic_check_circle_black_24dp') : $r('app.media.ic_check_empty_24'))
          .width(48).height(48).padding(12).supportSvg2(true)
          .colorFilter(tintFilter(this.vm.selectedState(row.revId) === 2 ? wikiTheme.progressive :
            this.vm.selectedState(row.revId) === 3 ? $r('app.color.orange500') : wikiTheme.secondary))
          .onClick(() => this.selectRevision(row))
      } else { Blank().width(48) }
      Column() {
        Row() {
          Text(row.comment.length > 0 ? row.comment : $r('app.string.page_edit_history_comment_placeholder'))
            .fontSize(16).lineHeight(24).fontColor(row.comment.length > 0 ? wikiTheme.primary : wikiTheme.secondary)
            .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis }).layoutWeight(1)
          Text(row.time).fontSize(16).fontColor(wikiTheme.secondary)
        }.width('100%').alignItems(VerticalAlign.Top)
        Row({ space: 12 }) {
          Row({ space: 8 }) {
            Image(row.isAnon ? $r('app.media.ic_anonymous_ooui') : row.isTemp ? $r('app.media.ic_temp_account') : $r('app.media.ic_user_avatar'))
              .width(20).height(20).supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary))
            Text(row.user).fontSize(14).fontColor(wikiTheme.primary).maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
          }.padding({ left: 8, right: 8, top: 8, bottom: 8 }).backgroundColor(wikiTheme.background)
            .borderRadius(4).onClick(() => {
              this.selectedUser = row.user
              this.selectedRevision = row.revId
              this.selectedAnon = row.isAnon
            })
          Text(row.diffSize > 0 ? '+' + row.diffSize.toString() : row.diffSize.toString())
            .fontSize(14).fontWeight(FontWeight.Medium)
            .fontColor(row.diffSize > 0 ? $r('app.color.green600') : row.diffSize < 0 ? $r('app.color.red500') : wikiTheme.secondary)
        }.margin({ top: 8, bottom: 16 })
      }.layoutWeight(1).alignItems(HorizontalAlign.Start).padding({ top: 16, right: 16 })
    }.width('100%').backgroundColor(wikiTheme.paper)
      .border({ width: 1, color: this.vm.selectedState(row.revId) === 2 ? wikiTheme.progressive :
        this.vm.selectedState(row.revId) === 3 ? $r('app.color.orange500') : wikiTheme.border })
      .borderRadius(8).margin({ top: 8, bottom: 8 })
      .onClick(() => { if (this.vm.comparing) this.selectRevision(row); else this.openDetails(row.revId) })
      .gesture(LongPressGesture().onAction(() => {
        if (!this.vm.comparing) this.vm.toggleCompare()
        this.selectRevision(row)
      }))
  }

  @Builder
  private filterPopup() {
    Column() {
      Text($r('app.string.page_edit_history_filter_by')).fontSize(16).fontWeight(FontWeight.Bold)
        .fontColor(wikiTheme.primary).padding({ left: 16, right: 16, top: 13, bottom: 13 })
      this.filterOption({ value: '', label: $r('app.string.page_edit_history_filter_by_all', this.vm.stats?.allEdits ?? 0) })
      this.filterOption({ value: 'editors', label: $r('app.string.page_edit_history_filter_by_user', this.vm.stats?.userEdits ?? 0), icon: 'app.media.ic_user_avatar' })
      this.filterOption({ value: 'anonymous', label: $r('app.string.page_edit_history_filter_by_anon', this.vm.stats?.anonEdits ?? 0), icon: 'app.media.ic_temp_account' })
      this.filterOption({ value: 'bots', label: $r('app.string.page_edit_history_filter_by_bot', this.vm.stats?.botEdits ?? 0), icon: 'app.media.ic_robot_24' })
    }.alignItems(HorizontalAlign.Start).backgroundColor(wikiTheme.paper).borderRadius(8)
      .border({ width: 1, color: wikiTheme.border, radius: 8 })
  }

  @Builder
  private filterOption(option: EditHistoryFilterOption) {
    Row() {
      if (this.vm.filterType === option.value) {
        Image($r('app.media.ic_check_black_24dp')).width(24).height(24)
          .supportSvg2(true).colorFilter(tintFilter(wikiTheme.placeholder))
      } else { Blank().width(24).height(24) }
      Text(option.label).fontSize(16).fontColor(option.value === 'bots' ? wikiTheme.inactive : wikiTheme.primary)
        .layoutWeight(1).margin({ left: 16, right: 16 })
      if (option.icon) {
        Image(option.value === 'editors' ? $r('app.media.ic_user_avatar') :
          option.value === 'anonymous' ? $r('app.media.ic_temp_account') : $r('app.media.ic_robot_24'))
          .width(20).height(20).supportSvg2(true).colorFilter(tintFilter(wikiTheme.placeholder))
      }
    }.width('100%').padding({ left: 16, right: 16, top: 13, bottom: 13 })
      .onClick(() => { if (option.value !== 'bots') { this.vm.selectFilter(option.value); this.filterVisible = false } })
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        Column() {
          this.renderToolbar()
          Refresh({ refreshing: this.vm.loading }) {
            List() {
              if (!this.vm.searchActive) {
                ListItem() { this.statsHeader() }
                ListItem() { this.searchCard() }.padding({ left: 16, right: 16 })
              }
              if (this.vm.loading || this.vm.error.length > 0) {
                ListItem() { ItemListProgress({ loading: this.vm.loading, error: this.vm.error, onRetry: () => this.vm.reload() }) }
              } else {
                ForEach(this.vm.visibleRevisions(), (row: EditHistoryRevision, index: number) => {
                  if (index === 0 || row.date !== this.vm.visibleRevisions()[index - 1].date) {
                    ListItem() { HistorySeparator({ date: row.date }) }
                  }
                  ListItem() { this.revisionRow(row) }.padding({ left: 16, right: 16 })
                }, (row: EditHistoryRevision) => row.revId.toString() + '|' + row.comment + '|' + row.user + '|' + row.diffSize.toString())
                if (this.vm.visibleRevisions().length === 0) {
                  ListItem() {
                    Column() {
                      if (this.vm.searchActive) Text($r('app.string.search_results_count_zero')).fontColor(wikiTheme.primary)
                      Image($r('app.media.ic_empty_edits_message')).width(160).supportSvg2(true).margin({ top: 72 })
                      Text($r('app.string.page_edit_history_empty_search_message')).fontColor(wikiTheme.primary)
                        .textAlign(TextAlign.Center).margin({ top: 24 })
                        .onClick(() => { this.filterVisible = true })
                    }.width('100%').alignItems(HorizontalAlign.Center).padding({ left: 16, right: 16 })
                  }
                }
                if (this.vm.loadingMore || this.vm.appendError.length > 0) {
                  ListItem() { ItemListProgress({ loading: this.vm.loadingMore, error: this.vm.appendError, onRetry: () => this.vm.loadMore() }) }
                }
              }
            }.width('100%').height('100%').onReachEnd(() => this.vm.loadMore())
              .onScrollIndex((start: number) => { this.showScrolledTitle = start > 0 })
          }.onStateChange((status: RefreshStatus) => {
            if (status === RefreshStatus.Drag || status === RefreshStatus.OverDrag) this.userDragging = true
            if (status === RefreshStatus.Inactive || status === RefreshStatus.Done) this.userDragging = false
          }).onRefreshing(() => { if (this.userDragging) this.vm.reload() }).layoutWeight(1)
          if (this.vm.comparing) {
            Row({ space: 4 }) {
              if (this.vm.selectedFrom >= 0) {
                Text(this.vm.selectedTime(this.vm.selectedFrom)).fontColor(wikiTheme.progressive)
                  .padding({ left: 12, right: 12, top: 8, bottom: 8 })
                  .border({ width: 0.5, color: wikiTheme.progressive }).borderRadius(8)
              }
              if (this.vm.selectedTo >= 0) {
                Text(this.vm.selectedTime(this.vm.selectedTo)).fontColor($r('app.color.orange500'))
                  .padding({ left: 12, right: 12, top: 8, bottom: 8 })
                  .border({ width: 0.5, color: $r('app.color.orange500') }).borderRadius(8)
              }
              Blank().layoutWeight(1)
              Text($r('app.string.revision_compare_button')).fontSize(14)
                .fontColor(this.vm.selectedFrom >= 0 && this.vm.selectedTo >= 0 ? wikiTheme.progressive : wikiTheme.secondary)
                .onClick(() => {
                  if (this.vm.selectedFrom >= 0 && this.vm.selectedTo >= 0) this.openDetails(this.vm.selectedTo, this.vm.selectedFrom)
                })
            }.width('100%').height(64).padding({ left: 12, right: 16 })
              .backgroundColor(wikiTheme.paper)
          }
          if (this.compareWarning) {
            Text($r('app.string.revision_compare_two_only')).fontColor(wikiTheme.primary)
              .padding({ left: 16, right: 16, top: 8, bottom: 8 })
          }
        }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
        if (this.filterVisible) {
          Row() { this.filterPopup() }.width('100%').justifyContent(FlexAlign.End).margin({ top: 56 })
        }
      }.width('100%').height('100%')
    }.hideTitleBar(true).backgroundColor(wikiTheme.paper)
      .bindSheet(this.selectedUser.length > 0, this.userPopupSheet(), {
        showClose: false, backgroundColor: wikiTheme.paper,
        onDisappear: () => { this.selectedUser = '' }
      })
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack
        const args = (ctx.pathInfo.param as EditHistoryListArgs | undefined) ?? {}
        const title = args.pageTitle
        const display = typeof title === 'string' ? title : title?.displayText || title?.prefixedText || title?.text || ''
        const languageCode = typeof title === 'string' ? '' : title?.languageCode || ''
        this.vm.configure(display, languageCode)
      })
  }
}
