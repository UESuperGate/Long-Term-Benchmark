import { CallInfoPageViewModel } from './viewmodel/CallInfoPageViewModel'

@Builder
export function CallInfoPageBuilder() {
  CallInfoPage()
}

@ComponentV2
export struct CallInfoPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local private model: CallInfoPageViewModel = new CallInfoPageViewModel()

  @Builder
  settingsLink(label: Resource) {
    Row() {
      Text(label)
        .fontSize(16)
        .layoutWeight(1)
      Image($r('app.media.symbol_chevron_right_24'))
        .width(20)
        .height(20)
        .fillColor($r('app.color.signal_text_secondary'))
    }
    .width('100%')
    .constraintSize({ minHeight: 56 })
    .padding({ left: 16, right: 16, top: 12, bottom: 12 })
    .alignItems(VerticalAlign.Center)
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          Image($r('app.media.ic_arrow_back_black_24'))
            .width(24)
            .height(24)
            .onClick(() => {
              this.pathStack.pop()
            })
          Text(this.model.displayName)
            .fontSize(20)
            .fontWeight(FontWeight.Medium)
            .layoutWeight(1)
            .margin({ left: 32 })
        }
        .width('100%')
        .height(56)
        .padding({ left: 16, right: 16 })
        .alignItems(VerticalAlign.Center)

        Scroll() {
          Column() {
            Column() {
              Image($r('app.media.ic_avatar_abstract_02'))
                .width(80)
                .height(80)
                .borderRadius(40)
              Text(this.model.displayName)
                .fontSize(22)
                .fontWeight(FontWeight.Medium)
                .margin({ top: 12 })
            }
            .width('100%')
            .padding({ top: 24, bottom: 16 })
            .alignItems(HorizontalAlign.Center)

            Row() {
              Column() {
                Image($r('app.media.symbol_chat_24'))
                  .width(24)
                  .height(24)
                  .fillColor($r('app.color.signal_colorPrimary'))
                Text($r('app.string.ConversationSettingsFragment__message'))
                  .fontSize(12)
                  .margin({ top: 6 })
              }
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Center)
              .onClick(() => {
                this.pathStack.pushPathByName('ConversationPage', null)
              })
              Column() {
                Image($r('app.media.symbol_phone_24'))
                  .width(24)
                  .height(24)
                  .fillColor($r('app.color.signal_colorPrimary'))
                Text($r('app.string.ConversationSettingsFragment__audio'))
                  .fontSize(12)
                  .margin({ top: 6 })
              }
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Center)
            }
            .width('100%')
            .padding({ bottom: 16 })
            .alignItems(VerticalAlign.Center)

            Divider().color($r('app.color.signal_divider_minor'))
            Text($r('app.string.ConversationSettingsFragment__call'))
              .fontWeight(FontWeight.Bold)
              .width('100%')
              .padding({ left: 16, right: 16, top: 16, bottom: 8 })
            ForEach(this.model.callRows, (row: string, index: number) => {
              Row() {
                Image($r('app.media.symbol_phone_24'))
                  .width(20)
                  .height(20)
                  .margin({ right: 16 })
                Text(row)
                  .fontSize(16)
                  .layoutWeight(1)
              }
              .width('100%')
              .padding({ left: 16, right: 16, top: 12, bottom: 12 })
            }, (row: string, index: number) => `${index}_${row}`)

            this.settingsLink($r('app.string.ConversationSettingsFragment__disappearing_messages'))
            this.settingsLink($r('app.string.ConversationSettingsFragment__sounds_and_notifications'))
            this.settingsLink($r('app.string.ConversationSettingsFragment__view_safety_number'))
          }
          .alignItems(HorizontalAlign.Start)
          .width('100%')
        }
        .layoutWeight(1)
        .align(Alignment.TopStart)
      }
      .width('100%')
      .height('100%')
      .alignItems(HorizontalAlign.Start)
      .backgroundColor($r('app.color.signal_colorSurface2'))
    }
    .hideTitleBar(true)
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
    })
  }
}