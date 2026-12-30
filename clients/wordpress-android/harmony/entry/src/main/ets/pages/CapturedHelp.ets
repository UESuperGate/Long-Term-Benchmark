@Component
export struct CapturedHelp {
  onBack: () => void = () => {};
  onAction: (action: string) => void = (_action: string) => {};

  build() {
    Column() {
      Row() {
        Row() {
          Image($r('app.media.ic_arrow_back_black_24'))
            .width(24)
            .height(24)
        }
        .width(56)
        .height(56)
        .justifyContent(FlexAlign.Center)
        .onClick((): void => { this.onBack(); })

        Text($r('app.string.help'))
          .fontSize(20)
          .fontWeight(FontWeight.Bold)
          .fontColor('#000000')
          .margin({ left: 16 })
      }
      .width('100%')
      .height(56)
      .justifyContent(FlexAlign.Start)
      .alignItems(VerticalAlign.Center)

      Scroll() {
        Column() {
          Column() {
            Text($r('app.string.support_forum_title'))
              .fontSize(16)
              .fontColor('#212121')
            Text($r('app.string.support_forum_caption'))
              .fontSize(12)
              .fontColor('#666666')
          }
          .width('100%')
          .height(70)
          .padding({ left: 16, right: 16 })
          .alignItems(HorizontalAlign.Start)
          .justifyContent(FlexAlign.Center)
          .onClick((): void => { this.onAction('forum'); })

          Row() {
            Text($r('app.string.browse_our_faq_button'))
              .fontSize(16)
              .fontColor('#212121')
          }
          .width('100%')
          .height(54)
          .padding({ left: 16, right: 16 })
          .justifyContent(FlexAlign.Start)
          .alignItems(VerticalAlign.Center)
          .onClick((): void => { this.onAction('faq'); })

          Row()
            .width('100%')
            .height(1)
            .backgroundColor('#DDDDDD')

          Row() {
            Text($r('app.string.logs_button'))
              .fontSize(16)
              .fontColor('#212121')
          }
          .width('100%')
          .height(54)
          .padding({ left: 16, right: 16 })
          .justifyContent(FlexAlign.Start)
          .alignItems(VerticalAlign.Center)
          .onClick((): void => { this.onAction('logs'); })

          Row() {
            Text('Version 27.6')
              .fontSize(16)
              .fontColor('#666666')
          }
          .width('100%')
          .height(54)
          .padding({ left: 16, right: 16 })
          .justifyContent(FlexAlign.Start)
          .alignItems(VerticalAlign.Center)
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')
      .layoutWeight(1)
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#FFFFFF')
    .alignItems(HorizontalAlign.Start)
  }
}
