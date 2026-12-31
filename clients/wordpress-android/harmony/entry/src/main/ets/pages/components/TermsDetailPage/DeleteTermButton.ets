// TermsDataViewActivity.kt:288-318 DeleteTermButton
@ComponentV2
export struct DeleteTermButton {
  @Param deleteInProgress: boolean = false;
  @Event onDeleteTap: () => void = () => {};

  build() {
    Button({ type: ButtonType.Normal }) {
      Row({ space: 8 }) {
        Image($r('app.media.ic_trash_grey_dark_24dp'))
          .width(20)
          .height(20)
          .fillColor($r('app.color.m3_sys_color_light_error'))
        if (this.deleteInProgress) {
          LoadingProgress()
            .width(20)
            .height(20)
            .color($r('app.color.m3_sys_color_light_error'))
        } else {
          Text($r('app.string.delete'))
            .fontSize(16)
            .fontColor($r('app.color.m3_sys_color_light_error'))
        }
      }
    }
    .width('100%')
    .height(48)
    .backgroundColor(Color.Transparent)
    .stateEffect(true)
    .enabled(!this.deleteInProgress)
    .onClick(() => { this.onDeleteTap(); })
  }
}