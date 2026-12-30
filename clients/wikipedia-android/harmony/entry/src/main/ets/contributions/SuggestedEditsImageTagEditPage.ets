import { common } from '@kit.AbilityKit'
import { MediaWikiService } from '../shared/MediaWikiService'
import { vibrator } from '@kit.SensorServiceKit'
import { ColorMetrics } from '@kit.ArkUI'
import { wikiTheme } from '../configuration/WikiTheme'
import { withAlphaOf } from '../configuration/ThemeColor'
import { tintFilter } from '../configuration/IconTint'
import { WikipediaAlertDialog } from '../configuration/components/WikipediaAlertDialog/WikipediaAlertDialog'
import { WikiErrorView } from '../configuration/components/WikiErrorView/WikiErrorView'
import { HtmlText } from '../configuration/components/HtmlText/HtmlText'
import { ImageTag, TagEditParams, TagFileParams, TagResult } from './model/SuggestedEditsImageTagEditPage/ImageTag'
import { SuggestedEditsImageTagEditPageViewModel } from './viewmodel/SuggestedEditsImageTagEditPageViewModel'

@Builder
export function SuggestedEditsImageTagEditPageBuilder() {
  SuggestedEditsImageTagEditPage()
}

@ComponentV2
export struct SuggestedEditsImageTagEditPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: SuggestedEditsImageTagEditPageViewModel = new SuggestedEditsImageTagEditPageViewModel()
  @Local landscape: boolean = false
  @Local searching: boolean = false
  @Local confirming: boolean = false
  @Local zoom: number = 1
  @Local dx: number = 0
  @Local dy: number = 0
  @Local anchorX: number = 0
  @Local anchorY: number = 0
  private input: TextInputController = new TextInputController()

  aboutToDisappear(): void {
    this.vm.dispose()
  }

  private closeSearch(): void {
    this.searching = false
    this.vm.dismissSearch()
  }

  private back(): void {
    if (this.searching) {
      this.closeSearch()
    } else if (this.vm.hasSelection()) {
      this.confirming = true
    } else {
      this.pathStack.pop()
    }
  }

  private publish(): void {
    this.vm.publish(() => {
      const result: TagResult = { intentExtraAction: 'ADD_IMAGE_TAGS' }
      this.pathStack.pop(result)
    }, () => {
      this.getUIContext().getPromptAction().showToast({ message: $r('app.string.error_network_error') })
    }, () => {
      vibrator.startVibration({ type: 'time', duration: 50 }, { usage: 'touch' }).catch(() => {})
    })
  }

  private imageClick(): void {
    if (this.vm.showZoomHint()) {
      this.getUIContext().getPromptAction().showToast({
        message: $r('app.string.suggested_edits_image_zoom_tooltip'), duration: 3500, alignment: Alignment.Center
      })
    } else {
      const params: TagFileParams = { title: this.vm.title, allowEdit: true }
      this.pathStack.pushPathByName('FilePagePage', params)
    }
  }

  private resetZoom(): void {
    this.getUIContext().animateTo({ duration: 200 }, () => {
      this.zoom = 1
      this.dx = 0
      this.dy = 0
    })
  }

  private notice(): string {
    const manager = this.getUIContext().getHostContext()!.resourceManager
    return manager.getStringSync($r('app.string.suggested_edits_cc0_notice').id,
      manager.getStringSync($r('app.string.terms_of_use_url').id), manager.getStringSync($r('app.string.cc_0_url').id))
  }

  private dark(): boolean {
    return ColorMetrics.resourceColor(wikiTheme.paper).red < 128
  }

  private progressColor(): ResourceColor {
    return this.dark() ? $r('app.color.white') : wikiTheme.progressive
  }

  @Builder
  private renderToolbar() {
    Row() {
      Image($r('app.media.ic_arrow_back_black_24dp')).width(56).height(56).padding(16)
        .supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary)).matchTextDirection(true)
        .onClick(() => this.back())
      Text($r('app.string.suggested_edits_tag_images')).fontSize(20).fontWeight(FontWeight.Medium)
        .fontColor(wikiTheme.primary).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        .layoutWeight(1).margin({ left: 16, right: 16 })
    }.width('100%').height(56).backgroundColor(wikiTheme.paper)
  }

  @Builder
  private searchDialog() {
    Column() {
      Row() {
        TextInput({ text: this.vm.query, placeholder: $r('app.string.suggested_edits_image_tags_search'),
          controller: this.input })
          .fontSize(14).fontColor(wikiTheme.primary).placeholderColor(wikiTheme.placeholder)
          .height(48).layoutWeight(1).padding({ top: 14 }).backgroundColor(Color.Transparent)
          .id('imageTagQuery').defaultFocus(true)
          .onAppear(() => {
            this.getUIContext().getFocusController().requestFocus('imageTagQuery')
          })
          .onFocus(() => this.input.setTextSelection(0, this.vm.query.length))
          .onChange((value: string) => this.vm.search(value))
        Image($r('app.media.ic_search_white_24dp')).width(24).height(24)
          .supportSvg2(true).colorFilter(tintFilter(wikiTheme.placeholder))
      }.width('100%').padding({ left: 16, right: 16 })
      Divider().strokeWidth(1).color(wikiTheme.border).opacity(this.vm.searched ? 1 : 0)
      if (this.vm.searched && !this.vm.results.length) {
        Text($r('app.string.search_no_results_found')).fontColor(wikiTheme.placeholder)
          .fontSize(14).fontStyle(FontStyle.Italic).textAlign(TextAlign.Center).width('100%').height(48)
      } else if (this.vm.results.length) {
        List() {
          ForEach(this.vm.results, (item: ImageTag) => {
            ListItem() {
              Column({ space: 2 }) {
                Text(item.label).fontSize(14).lineHeight(18).fontWeight(FontWeight.Medium).fontColor(wikiTheme.primary)
                Text(item.description).fontSize(12).lineHeight(18).fontColor(wikiTheme.secondary)
              }.width('100%').alignItems(HorizontalAlign.Start).padding({ left: 16, right: 16, top: 8, bottom: 8 })
            }.onClick(async () => {
              await this.vm.select(item, true)
              this.closeSearch()
            })
          }, (item: ImageTag) => item.wikidataId + item.label + item.description)
        }.width('100%').flexShrink(1)
      }
    }.width('100%').borderRadius(6).backgroundColor(wikiTheme.background).clip(true)
  }

  @Builder
  private chip(tag?: ImageTag) {
    Row() {
      Row({ space: 2 }) {
        Image(tag?.selected ? $r('app.media.ic_chip_check_24px') : $r('app.media.ic_chip_add_24px'))
          .width(24).height(24).supportSvg2(true)
          .colorFilter(tintFilter(tag?.selected ? wikiTheme.primary : wikiTheme.placeholder))
        Text(tag?.label ?? $r('app.string.suggested_edits_image_tags_add_tag')).fontColor(wikiTheme.primary)
          .fontSize(14).fontWeight(FontWeight.Medium).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
      }.height(32).padding({ left: 8, right: 12 })
      .backgroundColor(!tag?.selected ? wikiTheme.border : !this.vm.success ? wikiTheme.background :
        this.dark() ? $r('app.color.blue600_30') : $r('app.color.blue300_15'))
      .border({ width: 1, radius: 16, color: !tag?.selected ? wikiTheme.border : !this.vm.success ? wikiTheme.progressive :
        this.dark() ? $r('app.color.green600') : $r('app.color.green700') })
    }.height(48).margin({ left: 8, right: 8 }).enabled(!this.vm.success)
    .onClick(async () => {
      if (tag) {
        await this.vm.select(tag, !tag.selected)
      } else {
        await this.vm.openSearch()
        this.searching = true
      }
    })
  }

  @Builder
  private tagsPanel() {
    Column() {
      if (this.vm.success && !this.vm.overlay) {
        Text($r('app.string.suggested_edits_image_tags_published_list')).fontSize(14)
          .fontStyle(FontStyle.Italic).fontColor(wikiTheme.placeholder).textAlign(TextAlign.Center)
      } else if (this.vm.hasSelection()) {
        HtmlText({ text: this.notice(), style: { size: 12 }, lineHeight: 18, color: wikiTheme.placeholder,
          linkStyle: wikiTheme.placeholder, textAlign: TextAlign.Center,
          linkInteractionListener: (url: string) => {
            const context = this.getUIContext().getHostContext() as common.UIAbilityContext
            context.openLink(url).catch(() => {})
          } })
      }
      Scroll() {
        Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Start }) {
          if (!this.vm.success || this.vm.overlay) {
            this.chip()
          }
          ForEach(this.vm.tags, (item: ImageTag) => {
            this.chip(item)
          }, (item: ImageTag) => item.wikidataId + item.label + String(item.selected))
        }.width('100%')
      }.width('100%').align(Alignment.TopStart).flexShrink(1).margin({ top: 12, bottom: 4 })
    }.width('100%').padding({ top: 5, left: 16, right: 16 }).backgroundColor(withAlphaOf(wikiTheme.paper, 0.8))
  }

  @Builder
  private card() {
    Stack({ alignContent: Alignment.TopStart }) {
      Image(this.vm.source).width('100%').height('65%').margin({ top: 64 }).objectFit(ImageFit.Contain)
        .accessibilityText(this.vm.caption).accessibilityDescription(this.vm.caption).draggable(false)
        .scale({ x: this.zoom, y: this.zoom, centerX: this.anchorX, centerY: this.anchorY })
        .translate({ x: this.dx, y: this.dy }).zIndex(this.zoom === 1 ? 0 : 3)
        .gesture(GestureGroup(GestureMode.Exclusive,
          PinchGesture().onActionStart((event: GestureEvent) => {
            this.anchorX = event.pinchCenterX
            this.anchorY = event.pinchCenterY
          }).onActionUpdate((event: GestureEvent) => {
            this.zoom = event.scale
            this.dx = event.pinchCenterX - this.anchorX
            this.dy = event.pinchCenterY - this.anchorY
          }).onActionEnd(() => this.resetZoom()).onActionCancel(() => this.resetZoom()),
          TapGesture().onAction(() => this.imageClick())))
      if (this.vm.caption.length) {
        Text(this.vm.caption).fontSize(14).fontColor(wikiTheme.placeholder).lineHeight(22)
          .padding({ top: 8, bottom: 5, left: 16, right: 16 }).width('100%').textAlign(TextAlign.Center)
          .maxLines(3).textOverflow({ overflow: TextOverflow.Ellipsis }).copyOption(CopyOptions.LocalDevice)
          .onCopy((value: string) => this.vm.copyCaption(value)).backgroundColor(withAlphaOf(wikiTheme.paper, 0.8))
      }
      Stack({ alignContent: Alignment.BottomStart }) {
        this.tagsPanel()
      }.width('100%').height('100%').hitTestBehavior(HitTestMode.Transparent)
      if (this.zoom > 1) {
        Column().width('100%').height('100%').backgroundColor($r('app.color.black')).opacity(Math.min(1, (this.zoom - 1) / 8))
          .hitTestBehavior(HitTestMode.None).zIndex(2)
      }
    }.width('100%').height('100%')
  }

  @Builder
  private progressOverlay() {
    Stack({ alignContent: Alignment.Center }) {
      LoadingProgress().width(48).height(48).color(this.progressColor())
        .opacity(this.vm.success ? 0 : 1).animation({ duration: 250 })
      Progress({ value: 100, total: 100, type: ProgressType.Ring }).width(48).height(48)
        .color(this.progressColor()).opacity(this.vm.success ? 1 : 0).animation({ duration: 250 })
      Image($r('app.media.ic_check_borderless')).width(34).height(34)
        .supportSvg2(true).colorFilter(tintFilter(this.progressColor()))
        .opacity(this.vm.success ? 1 : 0).animation({ duration: 500 })
      Text(this.vm.published ? $r('app.string.suggested_edits_image_tags_published') :
        $r('app.string.suggested_edits_image_tags_publishing')).fontSize(14).fontWeight(FontWeight.Medium)
        .fontColor(this.progressColor()).translate({ y: 38 })
    }.width('100%').height('100%').backgroundColor(withAlphaOf(wikiTheme.paper, 0.8))
    .hitTestBehavior(HitTestMode.Block)
  }

  @Builder
  private editor() {
    Column() {
      this.renderToolbar()
      Row() {
        Stack({ alignContent: Alignment.Center }) {
          if (this.vm.loading) {
            LoadingProgress().width(48).height(48).color(wikiTheme.progressive)
          } else if (this.vm.error) {
            Column() {
              WikiErrorView({ errorType: this.vm.error, retryClickListener: () => this.vm.load(),
                backClickListener: () => { this.pathStack.pop() } })
            }.padding({ left: 16, right: 16, top: 48, bottom: 48 })
          } else {
            this.card()
          }
          if (this.vm.overlay) {
            this.progressOverlay()
          }
        }.layoutWeight(1).height('100%').padding({ top: 4 })
        if (this.landscape) {
          Image($r('app.media.ic_check_black_24dp')).width(44).height(44).margin({ right: 24 })
            .padding(4).supportSvg2(true).colorFilter(tintFilter($r('app.color.white'))).backgroundColor(wikiTheme.progressive)
            .enabled(this.vm.canPublish()).opacity(this.vm.canPublish() ? 1 : 0.5).onClick(() => this.publish())
        }
      }.width('100%').layoutWeight(1)
      if (!this.landscape) {
        Text($r('app.string.description_edit_save')).height(44).padding({ left: 16, right: 16 })
          .fontSize(14).letterSpacing(0.56).fontWeight(FontWeight.Medium).fontColor($r('app.color.white'))
          .margin({ top: 10, bottom: 24 }).borderRadius(2).backgroundColor(wikiTheme.progressive)
          .enabled(this.vm.canPublish()).opacity(this.vm.canPublish() ? 1 : 0.5).onClick(() => this.publish())
      }
    }.width('100%').height('100%')
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.Center }) {
        this.editor()
        if (this.searching || this.confirming) {
          Column().width('100%').height('100%').backgroundColor(withAlphaOf($r('app.color.black'), 0.32))
            .hitTestBehavior(HitTestMode.Block).onClick(() => {
              if (this.searching) {
                this.closeSearch()
              }
            })
          if (this.searching) {
            Column() {
              this.searchDialog()
            }.width('100%').height('100%').padding(16).hitTestBehavior(HitTestMode.Transparent)
          } else {
            Column() {
              WikipediaAlertDialog({
                title: $r('app.string.talk_new_topic_exit_dialog_title'),
                message: $r('app.string.suggested_edits_image_tags_exit_dialog_message'),
                confirmButtonText: $r('app.string.edit_abandon_confirm_yes'),
                dismissButtonText: $r('app.string.edit_abandon_confirm_no'),
                onConfirmButtonClick: () => {
                  this.vm.dispose()
                  this.pathStack.pop()
                },
                onDismissButtonClick: () => { this.confirming = false }
              })
            }.padding(24)
          }
        }
      }.width('100%').height('100%').onAreaChange((_old: Area, area: Area) => {
        this.landscape = Number(area.width) > Number(area.height)
      })
    }.hideTitleBar(true).backgroundColor(wikiTheme.paper)
    .onBackPressed(() => {
      this.back()
      return true
    })
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
      MediaWikiService.bindContext(this.getUIContext().getHostContext() as common.UIAbilityContext)
      if (this.vm.initialize(ctx.pathInfo.param as TagEditParams | undefined,
        this.getUIContext().getHostContext() as common.UIAbilityContext)) {
        this.pathStack.pushPathByName('SuggestedEditsImageTagsOnboardingPage', undefined)
      }
    })
  }
}
