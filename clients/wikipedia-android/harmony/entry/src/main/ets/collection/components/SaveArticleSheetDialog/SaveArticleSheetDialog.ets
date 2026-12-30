import { ComponentContent } from '@kit.ArkUI'
import promptAction from '@ohos.promptAction'
import { wikiTheme } from '../../../configuration/WikiTheme'
import { tintFilter } from '../../../configuration/IconTint'
import { HtmlText } from '../../../configuration/components/HtmlText/HtmlText'
import { SaveArticleUiModel, SaveCollectionUiModel } from '../../model/SaveArticleSheetDialog/SaveArticleSheetModels'
import { SaveArticleSheetDialogViewModel } from '../../viewmodel/SaveArticleSheetDialogViewModel'
import { SaveArticleAuxOptions, SaveArticleAuxDialogBuilder } from './SaveArticleAuxDialog'

@ComponentV2
export struct SaveArticleSheetDialog {
  @Require @Param article: SaveArticleUiModel
  @Param collections: SaveCollectionUiModel[] = []
  @Param existingTitles: string[] = []
  @Param listLimitReached: boolean = false
  @Event onInitialize: () => void = () => {}
  @Event onToggleSaved: (removeEverywhere: boolean) => void = () => {}
  @Event onCollectionToggle: (id: number) => void = () => {}
  @Event onCreateCollection: (title: string, description: string) => void = () => {}
  @Event onListLimit: () => void = () => {}
  @Event onDismiss: () => void = () => {}
  @Local private vm: SaveArticleSheetDialogViewModel = new SaveArticleSheetDialogViewModel()
  private aux?: ComponentContent<SaveArticleAuxOptions>

  aboutToAppear(): void {
    this.vm.initialize(this.article, this.collections)
    this.onInitialize()
  }

  @Monitor('article')
  private onArticleChanged(): void {
    this.vm.initialize(this.article, this.collections)
  }

  @Monitor('collections')
  private onCollectionsChanged(): void {
    this.vm.initialize(this.article, this.collections)
  }

  private closeAux(): void {
    if (this.aux) this.getUIContext().getPromptAction().closeCustomDialog(this.aux)
  }

  private openAux(kind: 'create' | 'unsave'): void {
    const options: SaveArticleAuxOptions = {
      kind: kind,
      existingTitles: this.existingTitles,
      cancel: () => this.closeAux(),
      create: (title: string, description: string) => {
        this.closeAux()
        this.onCreateCollection(title, description)
      },
      unsave: () => {
        this.closeAux()
        this.onToggleSaved(true)
      }
    }
    const content = new ComponentContent<SaveArticleAuxOptions>(this.getUIContext(),
      wrapBuilder(SaveArticleAuxDialogBuilder), options)
    this.aux = content
    this.getUIContext().getPromptAction().openCustomDialog(content, {
      width: '88%', cornerRadius: 28, backgroundBlurStyle: BlurStyle.NONE,
      backgroundColor: wikiTheme.paper, onDidDisappear: () => { content.dispose() }
    } as promptAction.BaseDialogOptions)
  }

  private toggleSaved(): void {
    if (this.article.isSaved && this.vm.hasCustomMembership()) this.openAux('unsave')
    else this.onToggleSaved(false)
  }

  private createCollection(): void {
    if (this.listLimitReached) {
      this.onListLimit()
      this.onDismiss()
    } else {
      this.openAux('create')
    }
  }

  build() {
    Column() {
      Row() {
        Column().width(32).height(4).borderRadius(2)
          .backgroundColor(wikiTheme.inactive).hitTestBehavior(HitTestMode.None)
      }.width('100%').justifyContent(FlexAlign.Center)
        .padding({ top: 22, bottom: 22 })
      Row() {
        Column() {
          HtmlText({ text: this.article.title, style: { size: 14, weight: FontWeight.Medium },
            color: wikiTheme.primary, maxLines: 2, lineHeight: 20 })
          if (this.article.description) {
            Text(this.article.description).fontSize(14).fontColor(wikiTheme.secondary)
              .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
              .margin({ top: 4 })
          }
        }.layoutWeight(1).alignItems(HorizontalAlign.Start)
        if (this.article.thumbUrl) {
          Image(this.article.thumbUrl).width(56).height(56).borderRadius(8)
            .objectFit(ImageFit.Cover).backgroundColor(wikiTheme.border)
        }
        Image(this.article.isSaved ? $r('app.media.ic_bookmark_white_24dp') :
          $r('app.media.ic_bookmark_border_white_24dp'))
          .supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary))
          .width(32).height(32).padding(4)
          .accessibilityText(this.article.isSaved ? $r('app.string.link_preview_dialog_saved_button') :
            $r('app.string.feed_card_add_to_default_list'))
          .accessibilityDescription(this.article.isSaved ? $r('app.string.link_preview_dialog_saved_button') :
            $r('app.string.feed_card_add_to_default_list'))
      }.width('100%').padding(16).onClick(() => this.toggleSaved())
      Divider().strokeWidth(0.5).color(wikiTheme.border)
      if (this.collections.length === 0) {
        Column() {
          Text($r('app.string.reading_lists_save_sheet_empty_title'))
            .fontSize(22).fontColor(wikiTheme.primary).textAlign(TextAlign.Center)
          Text($r('app.string.reading_lists_save_sheet_empty_message'))
            .fontSize(16).fontColor(wikiTheme.primary).textAlign(TextAlign.Center)
            .margin({ top: 8 })
          Button() {
            Row({ space: 6 }) {
              Image($r('app.media.ic_add_gray_white_24dp')).supportSvg2(true)
                .width(24).height(24).colorFilter(tintFilter(wikiTheme.paper))
              Text($r('app.string.reading_lists_create_new_collection'))
                .fontSize(14).fontColor(wikiTheme.paper)
            }
          }.backgroundColor(wikiTheme.progressive).margin({ top: 24 })
            .onClick(() => this.createCollection())
        }.width('100%').constraintSize({ minHeight: 320 })
          .justifyContent(FlexAlign.Center).alignItems(HorizontalAlign.Center)
          .backgroundColor(wikiTheme.background)
      } else {
        Column() {
          Row() {
            Text($r('app.string.reading_lists_tab_collections')).fontSize(16)
              .fontWeight(FontWeight.Medium).fontColor(wikiTheme.primary)
              .layoutWeight(1)
            Row({ space: 8 }) {
              Image($r('app.media.ic_add_gray_white_24dp')).supportSvg2(true)
                .colorFilter(tintFilter(wikiTheme.progressive)).width(20).height(20)
              Text($r('app.string.reading_lists_save_sheet_create'))
                .fontSize(14).fontColor(wikiTheme.progressive)
            }.onClick(() => this.createCollection())
          }.width('100%').padding({ left: 16, right: 16, top: 16, bottom: 8 })
          Scroll() {
            Column() {
              ForEach(this.collections, (collection: SaveCollectionUiModel) => {
                Row({ space: 12 }) {
                  Column() {
                    Text(collection.title).fontSize(16).fontWeight(FontWeight.Bold)
                      .fontColor(wikiTheme.primary).maxLines(2)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                    Text(this.vm.collectionSummary(this.getUIContext(), collection.totalPages))
                      .fontSize(14).fontColor(wikiTheme.secondary).margin({ top: 4 })
                  }.layoutWeight(1).alignItems(HorizontalAlign.Start)
                  if (collection.thumbUrl) {
                    Image(collection.thumbUrl).width(56).height(56).borderRadius(8)
                      .objectFit(ImageFit.Cover).backgroundColor(wikiTheme.border)
                  }
                  Image(collection.containsArticle ? $r('app.media.ic_check_circle_black_24dp') :
                    $r('app.media.ic_add_circle_24dp')).supportSvg2(true)
                    .colorFilter(tintFilter(wikiTheme.primary)).width(32).height(32).padding(4)
                }.width('100%').padding(16).onClick(() => this.onCollectionToggle(collection.id))
              }, (collection: SaveCollectionUiModel) =>
                `${collection.id}:${collection.title}:${collection.totalPages}:${collection.thumbUrl ?? ''}:${collection.containsArticle}`)
            }.width('100%').padding({ bottom: 16 }).alignItems(HorizontalAlign.Start)
          }.width('100%').align(Alignment.TopStart)
        }.width('100%').alignItems(HorizontalAlign.Start)
          .backgroundColor(wikiTheme.background)
      }
    }.width('100%').alignItems(HorizontalAlign.Start).backgroundColor(wikiTheme.paper)
  }
}
