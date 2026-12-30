import { RoutePayload } from '../launch/RoutePayload'
import { wikiTheme } from '../configuration/WikiTheme'
import { tintFilter } from '../configuration/IconTint'
import { ItemListProgress } from '../configuration/components/ItemListProgress/ItemListProgress'
import { ArchivedTalkPageRow } from './model/ArchivedTalkPagesPage/ArchivedTalkPageRow'
import { ArchivedTalkPagesPageViewModel } from './viewmodel/ArchivedTalkPagesPageViewModel'

interface ArchivedTalkTitleArg {
  text?: string
  prefixedText?: string
  displayText?: string
  languageCode?: string
}

interface ArchivedTalkPageArgs {
  pageTitle?: ArchivedTalkTitleArg | string
  namespace?: string
}

@Builder
export function ArchivedTalkPagesPageBuilder() {
  ArchivedTalkPagesPage()
}

@ComponentV2
export struct ArchivedTalkPagesPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: ArchivedTalkPagesPageViewModel = new ArchivedTalkPagesPageViewModel()

  private openArticle(): void {
    const articleTitle = this.vm.prefixedTitle.replace(/^(?:User talk):/i, 'User:').replace(/^Talk:/i, '')
    this.pathStack.pushPathByName('PagePage', {
      pageTitle: articleTitle,
      source: 'SOURCE_ARCHIVED_TALK', inNewTab: true, wikiSite: this.vm.languageCode
    } as RoutePayload)
  }

  private openArchive(row: ArchivedTalkPageRow): void {
    const pageTitle: ArchivedTalkTitleArg = { text: row.prefixedText, displayText: row.displayText,
      languageCode: this.vm.languageCode }
    const args: RoutePayload = {
      pageTitle: pageTitle,
      invokeSource: 'ARCHIVED_TALK_ACTIVITY'
    }
    this.pathStack.pushPathByName('TalkTopicsPage', args)
  }

  @Builder
  private archiveRow(row: ArchivedTalkPageRow) {
    Row() {
      Column() {
        Text(row.displayText).fontSize(16).fontWeight(FontWeight.Bold).lineHeight(24)
          .fontColor(wikiTheme.primary).maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
        if (row.description.length > 0) {
          Text(row.description).fontSize(14).lineHeight(24).fontColor(wikiTheme.secondary)
            .margin({ top: 6 }).maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
        }
      }.layoutWeight(1).alignItems(HorizontalAlign.Start)
      if (row.thumbUrl.length > 0) {
        Image(row.thumbUrl).width(56).height(56).borderRadius(8)
          .objectFit(ImageFit.Cover).margin({ left: 8 })
      }
    }.width('100%').padding({ left: 16, right: 16, top: 16, bottom: 16 })
      .backgroundColor(wikiTheme.paper).onClick(() => this.openArchive(row))
    Divider().height(1).color(wikiTheme.border).width('100%')
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          Image($r('app.media.ic_arrow_back_black_24dp')).width(48).height(48).padding(12)
            .supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary))
            .onClick(() => this.pathStack.pop())
          Text($r('app.string.talk_archived_title', this.vm.title)).fontSize(20)
            .fontColor(wikiTheme.primary).maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .layoutWeight(1).onClick(() => this.openArticle())
        }.width('100%').height(56).alignItems(VerticalAlign.Center)
          .backgroundColor(wikiTheme.paper)

        if (this.vm.loading) {
          ItemListProgress({ loading: true })
        } else if (this.vm.error.length > 0) {
          ItemListProgress({ loading: false, error: this.vm.error, onRetry: async () => await this.vm.reload() })
        } else {
          List() {
            ForEach(this.vm.rows, (row: ArchivedTalkPageRow) => {
              ListItem() { this.archiveRow(row) }
            }, (row: ArchivedTalkPageRow) => row.prefixedText + '|' + row.displayText + '|' + row.description + '|' + row.thumbUrl)
            if (this.vm.rows.length === 0 && this.vm.endOfPagination) {
              ListItem() { ItemListProgress({ loading: false, emptyMessage: $r('app.string.archive_empty') }) }
            }
            if (this.vm.loadingMore || this.vm.appendError.length > 0) {
              ListItem() {
                ItemListProgress({ loading: this.vm.loadingMore, error: this.vm.appendError,
                  onRetry: async () => await this.vm.loadMore() })
              }
            }
          }.width('100%').layoutWeight(1)
            .onReachEnd(async () => await this.vm.loadMore())
        }
      }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
    }.hideTitleBar(true).backgroundColor(wikiTheme.paper)
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack
        const args = (ctx.pathInfo.param as ArchivedTalkPageArgs | undefined) ?? {}
        const titleArg = args.pageTitle
        const rawInput = typeof titleArg === 'string' ? titleArg : titleArg?.prefixedText || titleArg?.text || ''
        const raw = rawInput.includes(':') ? rawInput : (args.namespace || 'Talk') + ':' + rawInput
        const display = typeof titleArg === 'string' ? titleArg : titleArg?.displayText || rawInput
        const languageCode = typeof titleArg === 'string' ? '' : titleArg?.languageCode || ''
        this.vm.configure(raw, display, languageCode)
      })
  }
}
