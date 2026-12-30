import { RoutePayload } from '../launch/RoutePayload'
import { wikiTheme } from '../configuration/WikiTheme'
import { tintFilter } from '../configuration/IconTint'
import { PageItemView } from '../configuration/components/PageItemView/PageItemView'
import { ItemListProgress } from '../configuration/components/ItemListProgress/ItemListProgress'
import { WikiPageTitle } from '../configuration/components/ArticleCard/ArticleCardModels'
import { CategoryArgs } from './model/CategoryPage/CategoryModels'
import { CategoryPageViewModel } from './viewmodel/CategoryPageViewModel'
import { CategoryDialog } from './components/CategoryDialog/CategoryDialog'
import { LinkPreviewDialog } from '../reader/components/LinkPreviewDialog/LinkPreviewDialog'

@Builder
export function CategoryPageBuilder() {
  CategoryPage()
}

// CategoryActivity.kt, activity_category.xml
@ComponentV2
export struct CategoryPage {
  private pathStack: NavPathStack = new NavPathStack()
  private scroller: Scroller = new Scroller()
  @Local vm: CategoryPageViewModel = new CategoryPageViewModel()
  @Local showCategoryDialog: boolean = false
  @Local showLinkPreviewDialog: boolean = false

  @Builder
  private sharedSheet() {
    if (this.showCategoryDialog) {
      CategoryDialog({ pageTitle: this.vm.pageTitle, categories: this.vm.parentCategories,
        loading: this.vm.parentLoading, errorMessage: this.vm.parentError,
        onOpenCategory: (category: WikiPageTitle) => {
          this.showCategoryDialog = false
          this.pathStack.pushPathByName('CategoryPage', { title: category } as RoutePayload)
        }, onDismiss: () => { this.showCategoryDialog = false } })
    } else if (this.vm.preview) {
      LinkPreviewDialog({ data: {
        title: this.vm.preview.title.displayText ?? this.vm.preview.title.text,
        pageUri: this.vm.preview.title.text, extractHtml: this.vm.preview.title.description ?? '',
        thumbnailUrl: this.vm.preview.title.thumbUrl
      }, state: 'content', onDismiss: () => { this.showLinkPreviewDialog = false },
      onOpenPage: (newTab: boolean) => {
        this.showLinkPreviewDialog = false
        this.pathStack.pushPathByName('PagePage', { title: this.vm.preview!.title, newTab: newTab } as RoutePayload)
      } })
    }
  }

  aboutToDisappear(): void {
    this.vm.stop()
  }

  private openMember(item: WikiPageTitle): void {
    if (this.showCategoryDialog || this.showLinkPreviewDialog) return
    const args = this.vm.select(item)
    if (args) {
      this.pathStack.pushPathByName('CategoryPage', args)
    } else if (this.vm.preview) {
      // OVERLAY: LinkPreviewDialog
      this.showLinkPreviewDialog = true
    }
  }

  @Builder
  categoryMenu() {
    Menu() {
      MenuItem() {
        Row({ space: 12 }) {
          Image($r('app.media.ic_category_black_24dp')).width(24).height(24)
            .supportSvg2(true).colorFilter(tintFilter(wikiTheme.secondary))
          Text($r('app.string.action_item_categories')).fontSize(16).fontColor(wikiTheme.primary)
        }.height(48).padding({ left: 16, right: 16 })
      }.onClick(() => {
        if (this.showCategoryDialog || this.showLinkPreviewDialog) return
        // OVERLAY: CategoryDialog
        this.showCategoryDialog = true
        this.vm.loadParents()
      })
    }.backgroundColor(wikiTheme.paper).borderRadius(4)
  }

  @Builder
  renderToolbar() {
    Row() {
      Image($r('app.media.ic_arrow_back_black_24dp')).width(48).height(48).padding(12)
        .supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary)).matchTextDirection(true)
        .accessibilityText($r('app.string.search_back_button_content_description'))
        .accessibilityDescription($r('app.string.search_back_button_content_description'))
        .onClick(() => this.pathStack.pop())
      Text(this.vm.titleText(this.vm.pageTitle)).fontSize(20).fontWeight(FontWeight.Bold)
        .lineHeight(24).fontColor(wikiTheme.primary).maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
        .layoutWeight(1).margin({ left: 4 })
      Image($r('app.media.ic_more_vert_white_24dp')).width(48).height(48).padding(12)
        .supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary))
        .accessibilityText($r('app.string.menu_feed_overflow_label'))
        .accessibilityDescription($r('app.string.menu_feed_overflow_label'))
        .bindMenu(this.categoryMenu())
    }.width('100%').height(56).padding({ left: 4, right: 4 })
    .background(wikiTheme.paper, { ignoresLayoutSafeAreaEdges: [LayoutSafeAreaEdge.TOP] })
  }

  @Builder
  tab(subcategories: boolean, label: Resource) {
    Text(label).fontSize(16).fontWeight(FontWeight.Medium).lineHeight(24)
      .fontColor(this.vm.showSubcategories === subcategories ? wikiTheme.progressive : wikiTheme.placeholder)
      .textAlign(TextAlign.Center).height(48).layoutWeight(1)
      .border({ width: { bottom: 2 },
        color: this.vm.showSubcategories === subcategories ? wikiTheme.progressive : wikiTheme.border })
      .onClick(() => {
        if (this.vm.showSubcategories !== subcategories) {
          this.vm.showSubcategories = subcategories
        }
      })
  }

  @Builder
  member(item: WikiPageTitle) {
    Row({ space: 8 }) {
      PageItemView({
        title: this.vm.rowTitle(item), titleTypeface: FontWeight.Bold, description: item.description,
        titleMaxLines: 2147483647, descriptionMaxLines: 2147483647, imageVisible: false,
        action: () => this.openMember(item)
      }).layoutWeight(1)
      if (item.thumbUrl) {
        Image(item.thumbUrl).width(56).height(56).objectFit(ImageFit.Cover).borderRadius(8)
          .margin({ top: 16, bottom: 16 }).accessibilityText(this.vm.rowTitle(item))
          .accessibilityDescription(this.vm.rowTitle(item)).onClick(() => this.openMember(item))
      }
    }.width('100%').padding({ left: 16, right: 16 }).alignItems(VerticalAlign.Top)
  }

  build() {
    NavDestination() {
      Column() {
        this.renderToolbar()
        Row() {
          this.tab(false, $r('app.string.category_tab_articles'))
          this.tab(true, $r('app.string.category_tab_subcategories'))
        }.width('100%')
        List({ scroller: this.scroller }) {
          ForEach(this.vm.active().rows, (item: WikiPageTitle) => {
            ListItem() {
              this.member(item)
            }
          }, (item: WikiPageTitle) => JSON.stringify(item) + String(this.vm.showSubcategories))
          if (this.vm.active().loading || this.vm.active().error ||
            (this.vm.active().completed && this.vm.active().rows.length === 0)) {
            ListItem() {
              ItemListProgress({
                loading: this.vm.active().loading, error: this.vm.active().error,
                emptyMessage: this.vm.showSubcategories ? $r('app.string.subcategory_empty') : $r('app.string.category_empty'),
                onRetry: () => { this.vm.active().load() }
              })
            }
          }
        }.width('100%').layoutWeight(1).scrollBar(BarState.Auto)
        .divider({ strokeWidth: 0.5, color: wikiTheme.border })
        .onReachEnd(() => this.vm.active().append())
      }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
      .bindSheet(this.showCategoryDialog || this.showLinkPreviewDialog, this.sharedSheet(), {
        height: this.showCategoryDialog ? 320 : SheetSize.FIT_CONTENT,
        detents: this.showCategoryDialog ? [320, SheetSize.LARGE] : [SheetSize.FIT_CONTENT, SheetSize.LARGE],
        dragBar: this.showCategoryDialog, showClose: false, backgroundColor: wikiTheme.paper,
        onDisappear: () => { this.showCategoryDialog = false; this.showLinkPreviewDialog = false }
      })
    }.hideTitleBar(true).backgroundColor(wikiTheme.paper)
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
      const args = ctx.pathInfo.param as CategoryArgs | undefined
      const defaults: CategoryArgs = {}
      this.vm.open(args ?? defaults)
    })
  }
}
