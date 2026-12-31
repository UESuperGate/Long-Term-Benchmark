import { ClockSkewPageViewModel } from './viewmodel/ClockSkewPageViewModel'

@Builder
export function ClockSkewPageBuilder() {
  ClockSkewPage()
}

@ComponentV2
export struct ClockSkewPage {
  @Local private viewModel: ClockSkewPageViewModel = new ClockSkewPageViewModel()

  build() {
    NavDestination() {
      Column() {
        Text($r('app.string.ClockSkewActivity__title'))
          .width('100%')
          .textAlign(TextAlign.Center)
          .fontSize(32)

        Scroll() {
          Column() {
            Blank().height(64)
            Stack({ alignContent: Alignment.Center }) {
              Image($r('app.media.symbol_recent_24'))
                .width(96)
                .height(96)
                .fillColor($r('app.color.signal_colorPrimary'))
            }
            .width(150)
            .height(150)
            .borderRadius(75)
            .backgroundColor($r('app.color.signal_colorSurfaceVariant'))
            Blank().height(64)
            Text($r('app.string.ClockSkewActivity__date_inaccurate_description'))
              .width('100%')
              .textAlign(TextAlign.Center)
              .fontSize(16)
            Text($r('app.string.ClockSkewActivity__time_prefix', this.viewModel.deviceDateTime))
              .width('100%')
              .textAlign(TextAlign.Center)
              .fontSize(14)
              .fontColor($r('app.color.signal_colorOnSurfaceVariant'))
              .margin({ top: 16 })
          }
          .width('100%')
          .alignItems(HorizontalAlign.Center)
          .justifyContent(FlexAlign.Center)
        }
        .width('100%')
        .layoutWeight(1)
        .align(Alignment.Center)

        Button($r('app.string.ClockSkewActivity__adjust_date_button'))
          .width('100%')
          .backgroundColor($r('app.color.signal_colorPrimary'))
          .fontColor($r('app.color.signal_colorOnPrimary'))
          .onClick(() => {
            // UNWIRED: app/src/main/java/org/thoughtcrime/securesms/clockskew/ClockSkewActivity.kt:45 — system date settings require platform integration.
          })
      }
      .width('100%')
      .height('100%')
      .padding({ left: 32, right: 32, top: 24, bottom: 24 })
      .alignItems(HorizontalAlign.Center)
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.signal_colorSurface'))
    .onReady(() => { this.viewModel.refreshDateTime() })
    .onBackPressed(() => true)
  }
}
