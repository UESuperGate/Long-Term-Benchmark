import { systemShare } from '@kit.ShareKit'
import { uniformTypeDescriptor } from '@kit.ArkData'
import { pasteboard } from '@kit.BasicServicesKit'
import { common } from '@kit.AbilityKit'
import { wikiTheme } from '../configuration/WikiTheme'
import { WikiTopAppBar } from '../configuration/components/WikiTopAppBar/WikiTopAppBar'
import { DidYouKnowListItem } from '../configuration/components/DidYouKnowModule/DidYouKnowModule'
import { DidYouKnowPageSummary } from '../configuration/components/DidYouKnowModule/DidYouKnowModuleModels'
import { DidYouKnowPageViewModel } from './viewmodel/DidYouKnowPageViewModel'
import { DidYouKnowInput } from './model/DidYouKnowPage/DidYouKnowInput'
import { SaveArticleSheetDialog } from '../collection/components/SaveArticleSheetDialog/SaveArticleSheetDialog'
import { CollectionStore } from '../collection/model/CollectionStore'
import { SaveCollectionUiModel } from '../collection/model/SaveArticleSheetDialog/SaveArticleSheetModels'

@Builder
export function DidYouKnowPageBuilder() {
  DidYouKnowPage()
}

@ComponentV2
export struct DidYouKnowPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: DidYouKnowPageViewModel = new DidYouKnowPageViewModel()
  @Local activeItem: number = -1
  @Local showSaveArticleSheet: boolean = false

  @Builder
  private saveSheet() {
    SaveArticleSheetDialog({ article: { title: this.vm.selected.text,
      isSaved: this.vm.saved.includes(this.vm.selected.text) },
      collections: CollectionStore.readLists().filter((list) => list.id !== 0).map((list): SaveCollectionUiModel => ({
        id: list.id, title: list.listTitle,
        totalPages: CollectionStore.readArticles().filter((article) => article.listId === list.id).length,
        containsArticle: CollectionStore.readArticles().some((article) => article.listId === list.id &&
          article.apiTitle === this.vm.selected.text && article.lang === this.vm.wikiSite) })),
      existingTitles: CollectionStore.readLists().map((list) => list.listTitle),
      listLimitReached: CollectionStore.readLists().length >= 100,
      onToggleSaved: (removeEverywhere: boolean) => {
        const title = this.vm.selected.text
        if (removeEverywhere) CollectionStore.removeArticleEverywhere(title, this.vm.wikiSite)
        else CollectionStore.toggleDefaultArticle(title, this.vm.wikiSite)
        this.vm.refreshSaved()
        this.showSaveArticleSheet = false
      }, onCollectionToggle: (id: number) => {
        CollectionStore.toggleListArticle(this.vm.selected.text, this.vm.wikiSite, id)
        this.vm.refreshSaved()
      }, onCreateCollection: (title: string, description: string) => {
        CollectionStore.createList(title, description)
        this.vm.refreshSaved()
      }, onDismiss: () => { this.showSaveArticleSheet = false } })
  }

  private share(): void {
    const data = new systemShare.SharedData({
      utd: uniformTypeDescriptor.UniformDataType.PLAIN_TEXT, content: this.vm.url(this.vm.selected),
      title: this.vm.selected.text
    })
    new systemShare.ShareController(data).show(this.getUIContext().getHostContext() as common.UIAbilityContext, {})
      .catch(() => this.getUIContext().getPromptAction().showToast({ message: $r('app.string.error_unknown') }))
  }

  private copy(): void {
    const data = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, this.vm.url(this.vm.selected))
    pasteboard.getSystemPasteboard().setData(data)
      .then(() => this.getUIContext().getPromptAction().showToast({ message: $r('app.string.address_copied') }))
      .catch(() => this.getUIContext().getPromptAction().showToast({ message: $r('app.string.error_unknown') }))
  }

  @Builder
  option(label: Resource, action: () => void) {
    MenuItem({ content: label }).contentFont({ size: 16 }).contentFontColor(wikiTheme.primary)
      .onClick(() => {
        this.activeItem = -1
        action()
      })
  }

  @Builder
  pageMenu() {
    Menu() {
      this.option($r('app.string.menu_long_press_open_page'), () => this.vm.open(this.pathStack, this.vm.selected, false))
      this.option($r('app.string.menu_long_press_open_in_new_tab'), () => this.vm.open(this.pathStack, this.vm.selected, true))
      if (this.vm.saved.includes(this.vm.selected.text)) {
        this.option($r('app.string.link_preview_dialog_saved_button'), () => { this.showSaveArticleSheet = true })
      } else {
        this.option($r('app.string.feed_card_add_to_default_list'), () => { this.showSaveArticleSheet = true })
      }
      this.option($r('app.string.menu_page_share'), () => this.share())
      this.option($r('app.string.menu_long_press_copy_page'), () => this.copy())
    }.backgroundColor(wikiTheme.paper)
  }

  @Builder
  menuAnchor(index: number) {
    Blank().width(0).height(0)
      .bindMenu(this.activeItem === index, this.pageMenu(), {
        backgroundColor: wikiTheme.paper,
        onDisappear: () => {
          if (this.activeItem === index) {
            this.activeItem = -1
          }
        }
      })
  }

  build() {
    NavDestination() {
      Column() {
        WikiTopAppBar({
          title: $r('app.string.home_feed_did_you_know_title'),
          onNavigationClick: () => { this.pathStack.pop() }
        })
        List() {
          ForEach(this.vm.items, (html: string, index: number) => {
            ListItem() {
              DidYouKnowListItem({
                wikiSite: this.vm.wikiSite, dykHtml: html, itemIndex: index,
                onPageClick: title => this.vm.open(this.pathStack, title, true),
                pageOverflowContent: this.menuAnchor.bind(this),
                onPageOverflowClick: (summary: DidYouKnowPageSummary) => {
                  this.vm.refreshSaved()
                  this.vm.selected = summary.title
                  this.activeItem = index
                }
              })
            }
          }, (html: string, index: number) => index.toString() + this.vm.wikiSite + html)
        }.width('100%').layoutWeight(1).padding({ left: 16, right: 16 }).scrollBar(BarState.Off)
      }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
    }.hideTitleBar(true).backgroundColor(wikiTheme.paper)
    .bindSheet(this.showSaveArticleSheet, this.saveSheet(), {
      showClose: false, backgroundColor: wikiTheme.paper,
      onDisappear: () => { this.showSaveArticleSheet = false }
    })
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
      CollectionStore.open(this.getUIContext().getHostContext() as common.UIAbilityContext)
      this.vm.load(ctx.pathInfo.param as DidYouKnowInput)
    })
  }
}
