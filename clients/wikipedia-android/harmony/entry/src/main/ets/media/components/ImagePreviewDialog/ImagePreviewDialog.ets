import { common } from '@kit.AbilityKit'
import { i18n } from '@kit.LocalizationKit'
import { wikiTheme } from '../../../configuration/WikiTheme'
import { tintFilter } from '../../../configuration/IconTint'
import { HtmlText } from '../../../configuration/components/HtmlText/HtmlText'
import { ImagePreviewSummary, ImagePreviewDetail } from '../../model/ImagePreviewDialog/ImagePreviewSummary'
import { ImagePreviewDialogViewModel, ImagePreviewState } from '../../viewmodel/ImagePreviewDialogViewModel'

@ComponentV2
export struct ImagePreviewDialog {
  @Require @Param summary: ImagePreviewSummary
  @Param action: string | undefined = undefined
  @Param previewState: ImagePreviewState | undefined = undefined
  @Param errorType: string = 'generic'
  @Event onDismiss: () => void = () => {}
  @Local private vm: ImagePreviewDialogViewModel = new ImagePreviewDialogViewModel()
  @Local private zoom: number = 1

  aboutToAppear(): void {
    this.vm.initialize(this.summary)
    if (this.previewState) this.vm.state = this.previewState
  }

  private openExternal(url: string): void {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext
    context.startAbility({ action: 'ohos.want.action.viewData', uri: url }).catch(() => {})
  }

  @Builder
  private detail(row: ImagePreviewDetail) {
    Column() {
      Text(row.title).fontSize(14).fontWeight(FontWeight.Medium)
        .lineHeight(16).fontColor(wikiTheme.placeholder).margin({ top: 16, bottom: 2 })
      Row({ space: 6 }) {
        if (row.kind === 'moreInfo') {
          Text(this.vm.summary.imageFromCommons ?
            $r('app.string.suggested_edits_image_preview_dialog_file_page_link_text') :
            $r('app.string.suggested_edits_image_preview_dialog_file_page_wikipedia_link_text'))
            .fontSize(20).lineHeight(28).fontColor(wikiTheme.progressive)
            .onClick(() => this.openExternal(row.url ?? ''))
        } else {
          HtmlText({ text: row.text, style: { size: 20 }, lineHeight: 28,
            color: row.url ? wikiTheme.progressive : wikiTheme.primary,
            linkInteractionListener: (url: string) => this.openExternal(url) })
            .onClick(() => { if (row.url) this.openExternal(row.url) })
        }
        if (row.url) {
          Image($r('app.media.ic_open_in_new_black_24px')).supportSvg2(true)
            .colorFilter(tintFilter(wikiTheme.progressive)).width(18).height(18)
            .margin({ top: 1 }).onClick(() => this.openExternal(row.url ?? ''))
        }
      }.margin({ bottom: 16 })
      if (!row.noDivider) {
        Divider().strokeWidth(1).color(wikiTheme.border).width('100%')
      }
    }.width('100%').padding({ left: 16, right: 16 }).alignItems(HorizontalAlign.Start)
  }

  build() {
    Column() {
      Scroll() {
        Column() {
          Row() {
            Image($r('app.media.ic_keyboard_arrow_up_black_24dp')).supportSvg2(true)
              .colorFilter(tintFilter(wikiTheme.placeholder)).width(48).height(48).padding(12)
              .scale({ x: 1, y: -1 })
            Text(this.vm.title()).fontSize(14).fontFamily('serif').lineHeight(20)
              .fontColor(wikiTheme.primary).maxLines(3)
              .textOverflow({ overflow: TextOverflow.Ellipsis }).layoutWeight(1)
              .margin({ right: 16 })
          }.width('100%').constraintSize({ minHeight: 64 })
            .padding({ top: 4, bottom: 4 }).onClick(() => this.onDismiss())
          if (this.vm.state === 'loading') {
            LoadingProgress().width(48).height(48).color(wikiTheme.progressive)
              .alignSelf(ItemAlign.Center)
          } else if (this.vm.state === 'error') {
            Column() {
              Image(this.errorType === 'offline' ? $r('app.media.ic_no_article') :
                $r('app.media.ic_error_black_24dp')).supportSvg2(true)
                .colorFilter(tintFilter(wikiTheme.secondary)).width(64).height(64).margin(16)
              if (this.errorType === 'offline') {
                Text($r('app.string.page_offline_notice_cannot_load_while_offline'))
                  .fontSize(16).fontColor(wikiTheme.primary).textAlign(TextAlign.Center)
                Text($r('app.string.page_offline_notice_add_to_reading_list'))
                  .fontSize(16).fontColor(wikiTheme.primary).textAlign(TextAlign.Center)
              } else {
                Text(this.errorType === 'missing' ? $r('app.string.error_page_does_not_exist') :
                  $r('app.string.error_message_generic')).fontSize(16)
                  .fontColor(wikiTheme.primary).textAlign(TextAlign.Center)
                  .margin({ left: 16, right: 16 })
              }
            }.width('100%').margin({ top: 32, bottom: 32 })
          } else {
            if (this.vm.summary.thumbnailUrl) {
              Image(this.vm.summary.thumbnailUrl).width('100%')
                .aspectRatio((this.vm.summary.thumbnailWidth ?? 1) / (this.vm.summary.thumbnailHeight ?? 1))
                .objectFit(ImageFit.Contain).scale({ x: this.zoom, y: this.zoom })
                .gesture(PinchGesture().onActionUpdate((event: GestureEvent) => {
                  this.zoom = Math.max(1, event.scale)
                }).onActionEnd(() => { this.zoom = 1 }).onActionCancel(() => { this.zoom = 1 }))
            }
            ForEach(this.vm.detailRows(this.action), (row: ImagePreviewDetail) => {
              this.detail(row)
            }, (row: ImagePreviewDetail) => row.kind + row.text + (row.url ?? ''))
          }
        }.width('100%').alignItems(HorizontalAlign.Start)
      }.width('100%').height('100%').align(Alignment.TopStart)
    }.width('100%').height('100%').backgroundColor(wikiTheme.paper)
      .direction(i18n.isRTL(this.summary.lang) ? Direction.Rtl : Direction.Ltr)
  }
}
