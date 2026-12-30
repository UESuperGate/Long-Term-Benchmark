import { wikiTheme } from '../configuration/WikiTheme'
import { WikiTopAppBar } from '../configuration/components/WikiTopAppBar/WikiTopAppBar'
import { ListItemView } from '../configuration/components/ListItemView/ListItemView'
import { TopReadArgs, TopReadSummary } from './model/TopReadArticlesPage/TopReadModels'
import { TopReadArticlesPageViewModel } from './viewmodel/TopReadArticlesPageViewModel'
import { SaveArticleSheetDialog } from '../collection/components/SaveArticleSheetDialog/SaveArticleSheetDialog'

@Builder
export function TopReadArticlesPageBuilder() {
  TopReadArticlesPage()
}

@ComponentV2
export struct TopReadArticlesPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: TopReadArticlesPageViewModel = new TopReadArticlesPageViewModel()
  // STATE-UNREAD: visibility consumed by overlay integration.
  @Local showSave: boolean = false
  @Local savedTitles: string[] = []

  @Builder
  private saveSheet() {
    if (this.vm.selected) {
      SaveArticleSheetDialog({
        article: { title: this.vm.selected.displayText ?? this.vm.selected.text,
          description: this.vm.selected.description, thumbUrl: this.vm.selected.thumbUrl,
          isSaved: this.savedTitles.includes(this.vm.selected.text) },
        onToggleSaved: () => {
          if (this.vm.selected) {
            const title = this.vm.selected.text
            this.savedTitles = this.savedTitles.includes(title) ?
              this.savedTitles.filter((item: string) => item !== title) : [...this.savedTitles, title]
          }
          this.showSave = false
        },
        onDismiss: () => { this.showSave = false }
      })
    }
  }

  build() {
    NavDestination() {
      Column() {
        WikiTopAppBar({
          title: $r('app.string.top_read_activity_title', this.vm.date),
          onNavigationClick: () => { this.pathStack.pop() }
        })
        List() {
          ForEach(this.vm.articles, (article: TopReadSummary) => {
            ListItem() {
              Column() {
                Row() {
                  ListItemView({
                    title: this.vm.title(article).displayText ?? '',
                    subtitle: article.description,
                    image: article.thumbnail?.source ?? article.thumbnailUrl,
                    onSelectPage: (background: boolean) => {
                      this.vm.open(article, background, this.pathStack, this.getUIContext())
                    },
                    onSavePage: () => {
                      this.vm.save(article)
                      // OVERLAY: SaveArticleSheetDialog
                      this.showSave = true
                    }
                  }).opacity(article.availableOffline === false ? 0.5 : 1)
                }.width('100%').padding({ left: this.vm.rtl ? 16 : 14, right: this.vm.rtl ? 14 : 16 })
                Divider().strokeWidth(0.5).color(wikiTheme.border)
              }.width('100%')
            }
          }, (article: TopReadSummary, index: number) => index.toString() + JSON.stringify(article))
        }.width('100%').layoutWeight(1).padding({ top: 0.5 })
        .direction(this.vm.rtl ? Direction.Rtl : Direction.Ltr)
      }.width('100%').height('100%')
      .bindSheet(this.showSave, this.saveSheet(), {
        showClose: false, backgroundColor: wikiTheme.paper,
        onDisappear: () => { this.showSave = false }
      })
    }
    .hideTitleBar(true)
    .backgroundColor(wikiTheme.paper)
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
      this.vm.load(ctx.pathInfo.param as TopReadArgs)
    })
  }
}
