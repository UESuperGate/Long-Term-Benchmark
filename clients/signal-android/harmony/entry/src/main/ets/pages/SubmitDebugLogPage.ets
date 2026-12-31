import { SubmitDebugLogPageViewModel } from './viewmodel/SubmitDebugLogPageViewModel'

interface SubmitDebugLogArgs {
  viewOnly?: boolean
}

@Builder
export function SubmitDebugLogPageBuilder() {
  SubmitDebugLogPage()
}

@ComponentV2
export struct SubmitDebugLogPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local private model: SubmitDebugLogPageViewModel = new SubmitDebugLogPageViewModel()
  private scroller: Scroller = new Scroller()

  build() {
    NavDestination() {
      Column() {
        Row() {
          Image($r('app.media.symbol_arrow_start_24'))
            .width(24)
            .height(24)
            .onClick(() => {
              if (this.model.searching) {
                this.model.searching = false
              } else {
                this.pathStack.pop()
              }
            })
          if (this.model.searching) {
            TextInput().layoutWeight(1).margin({ left: 12 })
          } else {
            Text($r('app.string.HelpSettingsFragment__debug_log'))
              .layoutWeight(1)
              .fontSize(20)
              .margin({ left: 16 })
          }
          Image($r('app.media.symbol_search_24'))
            .width(24)
            .height(24)
            .onClick(() => {
              this.model.searching = !this.model.searching
            })
        }
        .width('100%')
        .height(56)
        .padding({ left: 16, right: 16 })
        .alignItems(VerticalAlign.Center)

        if (!this.model.viewOnly) {
          Text($r('app.string.SubmitDebugLogActivity_your_log_will_be_posted_online'))
            .width('100%')
            .padding(8)
            .backgroundColor($r('app.color.core_yellow'))
            .fontColor($r('app.color.core_black'))
        }

        Scroll(this.scroller) {
          Column() {
            ForEach(this.model.logLines, (line: string, index: number) => {
              Text(line)
                .fontSize(12)
                .fontFamily('monospace')
                .fontColor($r('app.color.core_white'))
                .width('100%')
                .padding({ left: 8, right: 8, top: 2, bottom: 2 })
            }, (line: string, index: number) => `${index}_${line}`)
          }
          .alignItems(HorizontalAlign.Start)
          .width('100%')
        }
        .layoutWeight(1)
        .width('100%')
        .backgroundColor($r('app.color.transparent_black'))
        .align(Alignment.TopStart)

        if (this.model.searching) {
          Column() {
            Scroll() {
              Row() {
                Text($r('app.string.SubmitDebugLogActivity_verbose'))
                  .fontSize(12)
                  .textCase(TextCase.UpperCase)
                  .padding({ left: 8, right: 8, top: 6, bottom: 6 })
                  .borderRadius(16)
                  .backgroundColor(this.model.filterVerbose ?
                    $r('app.color.signal_colorPrimary') :
                    $r('app.color.signal_background_secondary'))
                  .margin({ right: 6 })
                  .onClick(() => {
                    this.model.filterVerbose = !this.model.filterVerbose
                  })
                // CLICK-SINK: debug level chip reserved for search UI mock (SubmitDebugLogActivity.java).
                Text($r('app.string.SubmitDebugLogActivity_debug'))
                  .fontSize(12)
                  .textCase(TextCase.UpperCase)
                  .padding({ left: 8, right: 8, top: 6, bottom: 6 })
                  .borderRadius(16)
                  .backgroundColor($r('app.color.signal_background_secondary'))
                  .margin({ right: 6 })
                  .onClick(() => {
                    return
                  })
                Text($r('app.string.SubmitDebugLogActivity_info'))
                  .fontSize(12)
                  .textCase(TextCase.UpperCase)
                  .padding({ left: 8, right: 8, top: 6, bottom: 6 })
                  .borderRadius(16)
                  .backgroundColor(this.model.filterInfo ?
                    $r('app.color.signal_colorPrimary') :
                    $r('app.color.signal_background_secondary'))
                  .margin({ right: 6 })
                  .onClick(() => {
                    this.model.filterInfo = !this.model.filterInfo
                  })
                // CLICK-SINK: warn/error chips mirror non-togglable Android log levels in mock UI.
                Text($r('app.string.SubmitDebugLogActivity_warning'))
                  .fontSize(12)
                  .textCase(TextCase.UpperCase)
                  .padding({ left: 8, right: 8, top: 6, bottom: 6 })
                  .borderRadius(16)
                  .backgroundColor($r('app.color.signal_background_secondary'))
                  .margin({ right: 6 })
                Text($r('app.string.SubmitDebugLogActivity_error'))
                  .fontSize(12)
                  .textCase(TextCase.UpperCase)
                  .padding({ left: 8, right: 8, top: 6, bottom: 6 })
                  .borderRadius(16)
                  .backgroundColor($r('app.color.signal_background_secondary'))
                  .margin({ right: 6 })
              }
            }
            .scrollable(ScrollDirection.Horizontal)
            .align(Alignment.Start)
            .width('100%')
            Row() {
              Image($r('app.media.symbol_filter_24')).width(24).height(24).margin({ right: 8 })
              Text(this.model.searchPosition).layoutWeight(1)
              Image($r('app.media.symbol_chevron_up_24')).width(24).height(24).margin({ right: 8 })
              Image($r('app.media.symbol_chevron_down_24')).width(24).height(24)
            }
            .width('100%')
            .padding(8)
            .alignItems(VerticalAlign.Center)
            .backgroundColor($r('app.color.signal_background_secondary'))
          }
        } else {
          Button(this.model.viewOnly ?
            $r('app.string.SubmitDebugLogActivity_close') :
            $r('app.string.SubmitDebugLogActivity_submit'))
            .width('100%')
            .margin(8)
            .enabled(!this.model.loading)
            .onClick(() => {
              if (this.model.viewOnly) {
                this.pathStack.pop()
              } else {
                // TODO(data-layer): SubmitDebugLogActivity submit flow.
              }
            })
        }
      }
      .width('100%')
      .height('100%')
      .alignItems(HorizontalAlign.Start)
      .backgroundColor($r('app.color.signal_colorBackground'))
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.signal_colorBackground'))
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
      const args = ctx.pathInfo.param as SubmitDebugLogArgs | undefined
      this.model.viewOnly = args?.viewOnly ?? false
    })
  }

}