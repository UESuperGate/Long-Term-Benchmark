import { RoutePayload } from '../launch/RoutePayload'
import { wikiTheme } from '../configuration/WikiTheme'
import { tintFilter } from '../configuration/IconTint'
import { WikiCard } from '../configuration/components/WikiCard/WikiCard'
import { HistorySeparator } from '../configuration/components/HistorySeparator/HistorySeparator'
import { ItemListProgress } from '../configuration/components/ItemListProgress/ItemListProgress'
import { HtmlText } from '../configuration/components/HtmlText/HtmlText'
import { UserContribRow } from './model/UserContribListPage/UserContribRow'
import { UserContribListPageViewModel } from './viewmodel/UserContribListPageViewModel'
import { UserTalkPopupHelperDialog } from './components/UserTalkPopupHelperDialog/UserTalkPopupHelperDialog'

interface UserContribListArgs {
  userName?: string
  languageCode?: string
}

interface UserContribFilterResult {
  languageCode?: string
  excludedFilterCount?: number
}

@Builder
export function UserContribListPageBuilder() {
  UserContribListPage()
}

@ComponentV2
export struct UserContribListPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: UserContribListPageViewModel = new UserContribListPageViewModel()
  @Local dragging: boolean = false
  @Local showToolbarTitle: boolean = false
  @Local showUserPopup: boolean = false

  @Builder
  private userPopupSheet() {
    UserTalkPopupHelperDialog({ pageTitle: { wikiSite: this.vm.languageCode, text: this.vm.userName },
      revisionId: 0, pageId: 0, mode: 'menu', onDismiss: () => { this.showUserPopup = false },
      onProfile: () => this.pathStack.pushPathByName('PagePage', {
        pageTitle: `User:${this.vm.userName}`, source: 'SOURCE_USER_CONTRIBUTIONS' } as RoutePayload),
      onTalk: () => this.pathStack.pushPathByName('TalkTopicsPage', {
        pageTitle: `User talk:${this.vm.userName}`, invokeSource: 'USER_CONTRIBUTIONS_ACTIVITY' } as RoutePayload),
      onContributions: () => { this.showUserPopup = false } })
  }

  private openFilter(): void {
    this.pathStack.pushPathByName('UserContribFilterPage', {} as RoutePayload, async (popInfo: PopInfo) => {
      if (popInfo.result) {
        const filter = popInfo.result as UserContribFilterResult
        await this.vm.applyFilters(filter.languageCode ?? this.vm.languageCode,
          filter.excludedFilterCount ?? this.vm.excludedFilterCount)
      }
    })
  }

  private openEdit(row: UserContribRow): void {
    const pageTitle: RoutePayload = { text: row.title, languageCode: this.vm.languageCode }
    const args: RoutePayload = {
      pageTitle: pageTitle,
      pageId: row.pageId, revisionTo: row.revisionId
    }
    this.pathStack.pushPathByName('ArticleEditDetailsPage', args)
  }

  private emptyMessage(): string {
    return this.getUIContext().getHostContext()!.resourceManager.getStringSync(
      $r('app.string.page_edit_history_empty_search_message').id)
  }

  @Builder
  private renderToolbar() {
    Row() {
      Image($r('app.media.ic_arrow_back_black_24dp')).width(48).height(48).padding(12)
        .supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary))
        .onClick(() => this.pathStack.pop())
      if (this.vm.searchActive) {
        TextInput({ text: this.vm.currentQuery,
          placeholder: $r('app.string.page_edit_history_search_or_filter_edits_hint') })
          .layoutWeight(1).backgroundColor(wikiTheme.paper)
          .fontColor(wikiTheme.primary)
          .onChange((value: string) => { this.vm.currentQuery = value })
        Image($r('app.media.ic_close_black_24dp')).width(48).height(48).padding(12)
          .supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary))
          .onClick(() => this.vm.endSearch())
        Image($r('app.media.ic_baseline_tune_24')).width(48).height(48).padding(12)
          .supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary))
          .onClick(() => this.openFilter())
      } else if (this.showToolbarTitle) {
        Text($r('app.string.user_contrib_activity_title', this.vm.userName))
          .fontSize(20).fontColor(wikiTheme.primary).maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis }).layoutWeight(1)
      }
    }.width('100%').height(56).alignItems(VerticalAlign.Center).backgroundColor(wikiTheme.paper)
  }

  @Builder
  private stats() {
    if (this.vm.stats) {
      Column() {
        Text($r('app.string.user_contrib_activity_title', this.vm.userName))
          .fontSize(24).fontWeight(FontWeight.Bold).fontColor(wikiTheme.primary)
          .lineHeight(28).width('100%').onClick(() => { this.showUserPopup = true })
          .bindSheet(this.showUserPopup, this.userPopupSheet(), {
            showClose: false, backgroundColor: wikiTheme.paper,
            onDisappear: () => { this.showUserPopup = false }
          })
        if (this.vm.stats.totalEdits >= 0) {
          Text($r('app.plural.edits_since_year_per_wiki', this.vm.stats.totalEdits,
            this.vm.stats.totalEdits, this.vm.stats.registrationYear, this.vm.stats.projectName))
            .fontSize(16).fontColor($r('app.color.green700')).lineHeight(21)
            .margin({ top: 8 }).width('100%')
        }
      }.width('100%').alignItems(HorizontalAlign.Start).padding({ left: 16, right: 16 })
    }
  }

  @Builder
  private searchBar() {
    if (this.vm.stats) {
      Column() {
        WikiCard({ hasBorder: true, elevation: 0, shape: 22,
          action: () => this.vm.beginSearch() }) {
          Row() {
            Image($r('app.media.ic_search_white_24dp')).width(48).height(48).padding(12)
              .supportSvg2(true).colorFilter(tintFilter(wikiTheme.placeholder))
              .onClick(() => this.vm.beginSearch())
            Text($r('app.string.page_edit_history_search_or_filter_edits_hint'))
              .fontSize(14).fontColor(wikiTheme.secondary).layoutWeight(1)
              .onClick(() => this.vm.beginSearch())
            if (this.vm.excludedFilterCount > 0) {
              Text(this.vm.excludedFilterCount.toString()).fontSize(14)
                .fontWeight(FontWeight.Bold).fontColor(wikiTheme.progressive)
            }
            Image($r('app.media.ic_baseline_tune_24')).width(48).height(48).padding(12)
              .supportSvg2(true).colorFilter(tintFilter(this.vm.excludedFilterCount > 0 ?
                wikiTheme.progressive : wikiTheme.primary))
              .onClick(() => this.openFilter())
          }.width('100%').height(48).alignItems(VerticalAlign.Center)
        }
      }.width('100%').padding({ left: 16, right: 16, top: 16, bottom: 16 })
    }
  }

  @Builder
  private emptyView() {
    Column() {
      Text($r('app.string.search_results_count_zero')).fontSize(20)
        .fontColor(wikiTheme.primary).width('100%').textAlign(TextAlign.Center)
        .margin({ top: 16 })
      Image($r('app.media.ic_empty_edits_message')).width(160)
        .objectFit(ImageFit.Contain).margin({ top: 72 })
      HtmlText({ text: this.emptyMessage(), textAlign: TextAlign.Center,
        linkInteractionListener: () => this.openFilter() })
        .width('100%').margin({ top: 24 })
    }.width('100%').alignItems(HorizontalAlign.Center)
      .padding({ left: 16, right: 16 })
  }

  @Builder
  private contribution(row: UserContribRow) {
    Column() {
      WikiCard({ hasBorder: true, action: () => this.openEdit(row) }) {
      Column() {
        Row() {
          Text(row.title).fontSize(16).fontWeight(FontWeight.Bold).fontColor(wikiTheme.primary)
            .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
            .lineHeight(20).layoutWeight(1)
          Text(row.time).fontSize(16).fontColor(wikiTheme.secondary)
            .margin({ left: 8 })
        }.width('100%').alignItems(VerticalAlign.Top)
        Text(row.comment.length === 0 ? $r('app.string.page_edit_history_comment_placeholder') :
          row.minor ? $r('app.string.page_edit_history_minor_edit', row.comment) : row.comment)
          .fontSize(14).fontColor(row.comment.length > 0 ? wikiTheme.primary : wikiTheme.secondary)
          .fontStyle(row.comment.length > 0 ? FontStyle.Normal : FontStyle.Italic)
          .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
          .lineHeight(18).margin({ top: 12 }).width('100%')
        Row() {
          Text($r('app.plural.edit_diff_bytes', Math.abs(row.diffBytes),
            row.diffBytes > 0 ? '+' + row.diffBytes.toString() : row.diffBytes.toString()))
            .fontSize(14).fontWeight(FontWeight.Medium)
            .fontColor(row.diffBytes > 0 ? $r('app.color.green700') :
              row.diffBytes < 0 ? $r('app.color.red700') : wikiTheme.secondary)
            .layoutWeight(1)
          if (row.top) {
            Text($r('app.string.user_contrib_current')).fontSize(14)
              .fontStyle(FontStyle.Italic).fontColor(wikiTheme.secondary)
          }
        }.width('100%').margin({ top: 12 })
      }.width('100%').padding(16).alignItems(HorizontalAlign.Start)
      }
    }.width('100%').padding({ left: 16, right: 16, top: 8, bottom: 8 })
  }

  @Builder
  private list() {
    List() {
      if (!this.vm.searchActive) {
        ListItem() { this.stats() }
        ListItem() { this.searchBar() }
      }
      if (this.vm.loading) {
        ListItem() { ItemListProgress({ loading: true }) }
      } else if (this.vm.error.length > 0) {
        ListItem() { ItemListProgress({ loading: false, error: this.vm.error,
          onRetry: () => this.vm.reload() }) }
      } else {
        ForEach(this.vm.visibleRows(), (row: UserContribRow, index: number) => {
          if (index === 0 || row.date !== this.vm.visibleRows()[index - 1].date) {
            ListItem() { HistorySeparator({ date: row.date }) }
          }
          ListItem() { this.contribution(row) }
        }, (row: UserContribRow) => row.revisionId.toString() + '|' + row.title + '|' + row.comment + '|' +
          row.diffBytes.toString() + '|' + row.date + '|' + row.time + '|' + row.top.toString() +
          '|' + row.minor.toString())
        if (this.vm.visibleRows().length === 0 && this.vm.endOfPagination) {
          ListItem() { this.emptyView() }
        }
        if (this.vm.loadingMore || this.vm.appendError.length > 0) {
          ListItem() { ItemListProgress({ loading: this.vm.loadingMore, error: this.vm.appendError,
            onRetry: () => this.vm.loadMore() }) }
        }
      }
    }.width('100%').height('100%')
      .onReachEnd(() => this.vm.loadMore())
      .onScroll((offset: number) => { this.showToolbarTitle = offset > 0 })
  }

  build() {
    NavDestination() {
      Column() {
        this.renderToolbar()
        Refresh({ refreshing: this.vm.refreshing }) {
          this.list()
        }.width('100%').layoutWeight(1)
          .onStateChange((status: RefreshStatus) => {
            if (status === RefreshStatus.Drag || status === RefreshStatus.OverDrag) this.dragging = true
            else if (status === RefreshStatus.Inactive || status === RefreshStatus.Done) this.dragging = false
          })
          .onRefreshing(() => {
            if (this.dragging) { this.dragging = false; this.vm.refresh() }
          })
      }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
    }.hideTitleBar(true).backgroundColor(wikiTheme.paper)
      .onReady(async (ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack
        const args = (ctx.pathInfo.param as UserContribListArgs | undefined) ?? {}
        await this.vm.configure(args.userName ?? '', args.languageCode ?? '', this.getUIContext().getHostContext()!)
      })
  }
}
