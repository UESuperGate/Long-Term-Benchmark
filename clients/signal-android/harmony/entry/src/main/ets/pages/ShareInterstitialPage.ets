import { ShareInterstitialPageViewModel } from './viewmodel/ShareInterstitialPageViewModel'

interface ShareInterstitialParams {
  draftText?: string
  recipients?: string[]
}

@Builder
export function ShareInterstitialPageBuilder() {
  ShareInterstitialPage()
}

@ComponentV2
export struct ShareInterstitialPage {
  @Local vm: ShareInterstitialPageViewModel = new ShareInterstitialPageViewModel()
  private pathStack: NavPathStack = new NavPathStack()

  @Builder
  private pageToolbar() {
    Row() {
      Image($r('app.media.symbol_arrow_start_24'))
        .width(24)
        .height(24)
        .onClick(() => this.pathStack.pop())
      Text($r('app.string.ShareInterstitialActivity__share'))
        .fontSize(22)
        .fontColor($r('app.color.signal_colorOnSurface'))
        .margin({ left: 24 })
    }
    .width('100%')
    .height(56)
    .justifyContent(FlexAlign.Start)
    .padding({ left: 16, right: 16 })
  }

  @Builder
  private linkPreview() {
    if (this.vm.showPreview()) {
      Column() {
        Row() {
          Text(this.vm.previewUrl)
            .fontSize(16)
            .maxLines(2)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .fontColor($r('app.color.signal_colorOnSurface'))
            .layoutWeight(1)
          Image($r('app.media.symbol_x_24'))
            .width(18)
            .height(18)
            .margin({ left: 8, right: 6, top: 4 })
            .onClick(() => this.vm.hidePreview())
        }
        .justifyContent(FlexAlign.Start)
        Text(this.vm.previewSite())
          .fontSize(12)
          .fontColor($r('app.color.signal_colorOnSurfaceVariant'))
          .margin({ top: 2 })
        Divider().strokeWidth(1).color($r('app.color.signal_divider_major')).margin({ top: 6 })
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
      .padding({ left: 16, right: 16, top: 6, bottom: 6 })
    }
  }

  @Builder
  private footer() {
    Column() {
      Divider().strokeWidth(2).color($r('app.color.signal_divider_major'))
      Row() {
        Scroll() {
          Row() {
            ForEach(this.vm.recipients, (recipient: string, index: number) => {
              Text(index === 0 ? recipient : ', ' + recipient)
                .fontSize(16)
                .fontColor($r('app.color.signal_colorOnSurface'))
            }, (recipient: string, index: number) => `${index}-${recipient}`)
          }
          .height(44)
        }
        .scrollable(ScrollDirection.Horizontal)
        .align(Alignment.Start)
        .layoutWeight(1)
        .height(44)
        .margin({ left: 16 })
        Button() {
          if (this.vm.sending) {
            LoadingProgress().width(24).height(24)
          } else {
            Text($r('app.string.ShareActivity__send'))
          }
        }
        .enabled(this.vm.hasDraftText() && !this.vm.sending)
        .opacity(this.vm.hasDraftText() ? 1 : 0.5)
        .backgroundColor($r('app.color.signal_colorPrimary'))
        .margin({ left: 8, right: 16 })
        .onClick(() => {
          if (this.vm.hasDraftText()) {
            // OVERLAY: MultiShareDialogsDialog after MultiShareSender completes.
            this.vm.beginSending()
          }
        })
      }
      .width('100%')
      .justifyContent(FlexAlign.Start)
      .margin({ top: 16, bottom: 16 })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  build() {
    NavDestination() {
      Column() {
        this.pageToolbar()
        this.linkPreview()
        TextArea({ text: this.vm.draftText })
          .fontSize(16)
          .fontColor($r('app.color.signal_colorOnSurface'))
          .backgroundColor($r('app.color.signal_colorBackground'))
          .width('100%')
          .layoutWeight(1)
          .padding({ left: 16, right: 16, top: 8 })
          .onChange((value: string) => this.vm.setDraftText(value))
        this.footer()
      }
      .width('100%')
      .height('100%')
      .alignItems(HorizontalAlign.Start)
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.signal_colorBackground'))
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
      const params = ctx.pathInfo.param as ShareInterstitialParams | undefined
      if (params !== undefined) {
        this.vm.initialize(params.draftText ?? '', params.recipients ?? [])
      }
    })
  }
}
