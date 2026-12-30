import { LengthMetrics } from '@kit.ArkUI'
import { tintFilter } from '../configuration/IconTint'

@Builder
export function DescriptionEditSuccessPageBuilder() {
  DescriptionEditSuccessPage()
}

@ComponentV2
export struct DescriptionEditSuccessPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local private viewport: number = 0
  @Local private footerHeight: number = 0
  private hint: string[] = this.getUIContext().getHostContext()!.resourceManager
    .getStringSync($r('app.string.description_edit_success_article_edit_hint').id).split('^1')

  @Builder
  success() {
    Column() {
      Image($r('app.media.ic_illustration_description_success'))
        .width(80).height(80).matchTextDirection(true)
        .accessibilityLevel('no').margin(18)
      Text($r('app.string.description_edit_success_saved'))
        .fontSize(30).fontWeight(300).fontColor($r('app.color.white'))
        .textAlign(TextAlign.Center).margin(8)
      Text($r('app.string.description_edit_success_encouragement'))
        .fontSize(15).fontColor($r('app.color.gray300')).textAlign(TextAlign.Center)
        .margin({ bottom: 36 })
      Button($r('app.string.description_edit_success_done'), { type: ButtonType.Capsule })
        .constraintSize({ minHeight: 48 }).padding({ left: 16, right: 16 })
        .fontSize(16).fontWeight(FontWeight.Medium).fontColor($r('app.color.white'))
        .backgroundColor($r('app.color.blue300'))
        .onClick(() => {
          // DescriptionEditSuccessActivity.RESULT_OK_FROM_EDIT_SUCCESS
          this.pathStack.pop(1)
        })
    }
    .width('100%').padding({ top: 48 })
    .constraintSize({ minHeight: Math.max(0, this.viewport - this.footerHeight) })
    .justifyContent(FlexAlign.Center).alignItems(HorizontalAlign.Center)
  }

  @Builder
  tip() {
    Column() {
      Column() {
        Text($r('app.string.description_edit_success_did_you_know'))
          .fontSize(15).fontWeight(FontWeight.Bold).fontColor($r('app.color.gray300'))
          .margin({ bottom: 8 })
        Text() {
          Span(this.hint[0])
          if (this.hint.length > 1) {
            ImageSpan($r('app.media.ic_mode_edit_white_24dp'))
              .width('14fp').height('14fp').verticalAlign(ImageSpanAlignment.CENTER)
              .supportSvg2(true).colorFilter(tintFilter($r('app.color.gray300')))
            Span(this.hint[1])
          }
        }
        .fontColor($r('app.color.gray300')).fontSize(14).lineSpacing(LengthMetrics.fp(2.94))
        .textAlign(TextAlign.Center).constraintSize({ maxWidth: 336 })
      }
      .alignItems(HorizontalAlign.Center)
      .padding(16).border({ width: 1, color: $r('app.color.gray300') })
    }
    .alignItems(HorizontalAlign.Center)
    .width('100%').padding({ left: 24, right: 24, top: 24, bottom: 16 })
    .onAreaChange((_old: Area, area: Area) => {
      this.footerHeight = Number(area.height)
    })
  }

  build() {
    NavDestination() {
      Scroll() {
        Column() {
          this.success()
          this.tip()
        }.width('100%')
      }
      .align(Alignment.TopStart).width('100%').height('100%')
      .onAreaChange((_old: Area, area: Area) => {
        this.viewport = Number(area.height)
      })
    }
    .hideTitleBar(true)
    // BaseActivity.removeSplashBackground uses ThemeDark.Translucent's paper_color.
    .backgroundColor($r('app.color.gray700'))
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
    })
  }
}
