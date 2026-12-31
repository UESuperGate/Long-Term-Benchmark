import { HelpPageViewModel } from './viewmodel/HelpPageViewModel'

@ComponentV2
export struct HelpPage {
  @Param onNavigate: (name: string) => void = (_name: string) => {}
  @Local model: HelpPageViewModel = new HelpPageViewModel()
  @Local categoryLabels: string[] = []

  aboutToAppear(): void {
    const manager = this.getUIContext().getHostContext()?.resourceManager
    if (manager) {
      this.categoryLabels = manager.getStringArrayValueSync($r('app.strarray.HelpFragment__categories_6').id)
    }
  }

  build() {
    Column() {
      Row() {
        Text('‹')
          .fontSize(28)
          .fontColor($r('app.color.signal_colorOnSurface'))
          .onClick(() => this.onNavigate('AppSettingsPage'))
        Text($r('app.string.preferences__help'))
          .fontSize(20)
          .fontColor($r('app.color.signal_colorOnSurface'))
          .margin({ left: 16 })
      }
      .width('100%')
      .height(56)
      .padding({ left: 16, right: 16 })
      .alignItems(VerticalAlign.Center)

      Scroll() {
        Column() {
          Text($r('app.string.HelpFragment__contact_us'))
            .fontSize(14)
            .fontColor($r('app.color.signal_text_secondary'))
            .margin({ top: 8, bottom: 12 })
            .alignSelf(ItemAlign.Start)

          TextArea({
            placeholder: $r('app.string.HelpFragment__tell_us_whats_going_on'),
            text: this.model.problemText
          })
            .width('100%')
            .constraintSize({ minHeight: 144 })
            .margin({ bottom: 16 })
            .onChange((value: string) => this.model.setProblemText(value))

          Text($r('app.string.HelpFragment__tell_us_why_youre_reaching_out'))
            .fontSize(14)
            .fontColor($r('app.color.signal_text_secondary'))
            .margin({ bottom: 8 })
            .alignSelf(ItemAlign.Start)

          if (this.categoryLabels.length > 0) {
            Row() {
              Text(this.categoryLabels[this.model.categoryIndex] ?? '')
                .fontSize(16)
                .layoutWeight(1)
              Text('▼').fontSize(12).fontColor($r('app.color.signal_text_secondary'))
            }
            .width('100%')
            .padding(12)
            .margin({ bottom: 16 })
            .borderRadius(8)
            .backgroundColor($r('app.color.signal_colorSurfaceVariant'))
            .onClick(() => {
              const next = (this.model.categoryIndex + 1) % this.categoryLabels.length
              this.model.setCategoryIndex(next)
            })
          }

          Row() {
            Checkbox({ name: 'debugLog', group: 'help' })
              .select(this.model.includeDebugLog)
              .onChange((checked: boolean) => this.model.toggleDebugLog(checked))
            Text($r('app.string.HelpFragment__include_debug_log')).margin({ left: 8 })
          }
          .width('100%')
          .margin({ bottom: 16 })
          .alignItems(VerticalAlign.Center)

          Text($r('app.string.HelpFragment__have_you_read_our_faq_yet'))
            .fontSize(14)
            .fontColor($r('app.color.signal_text_secondary'))
            .margin({ bottom: 16 })
            .alignSelf(ItemAlign.Start)

          Button($r('app.string.HelpFragment__next'))
            .width('100%')
            .onClick(() => {
              if (!this.model.validate()) {
                return
              }
              // TODO: open support email with subject/body via platform intent equivalent.
            })
        }
        .width('100%')
        .padding({ left: 16, right: 16, bottom: 24 })
        .alignItems(HorizontalAlign.Start)
      }
      .align(Alignment.TopStart)
      .layoutWeight(1)
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.signal_background_primary'))
    .alignItems(HorizontalAlign.Start)
  }
}