/** Shortcut name prompt from AddQuickPressShortcutActivity.buildDialog. */
@ComponentV2
export struct AddQuickPressShortcutActivityDialog {
  @Param siteName: string = '';
  @Event onConfirm: (name: string) => void = (_name: string) => {};
  @Event onCancel: () => void = () => {};
  @Event onInvalid: () => void = () => {};
  @Local private shortcutName: string = '';

  aboutToAppear(): void {
    const resources = this.getUIContext().getHostContext()?.resourceManager;
    const format = resources?.getStringSync($r('app.string.quickpress_shortcut_with_account_param').id) ?? '';
    this.shortcutName = format.replace('%s', this.siteName);
  }

  build() {
    Column() {
      Text($r('app.string.quickpress_add_alert_title'))
        .fontSize(20)
        .fontWeight(FontWeight.Medium)
        .width('100%')
      TextInput({ text: this.shortcutName })
        .type(InputType.Normal)
        .onChange((value: string) => { this.shortcutName = value; })
        .width('100%')
        .margin({ top: 24, bottom: 12 })
      Row() {
        Button($r('app.string.cancel'), { type: ButtonType.Normal })
          .onClick(() => this.onCancel())
        Button($r('app.string.add'), { type: ButtonType.Normal })
          .onClick(() => {
            if (this.shortcutName.length === 0) {
              this.onInvalid();
            } else {
              this.onConfirm(this.shortcutName);
            }
          })
      }.width('100%').justifyContent(FlexAlign.End)
    }
    .width('100%')
    .padding(24)
    .alignItems(HorizontalAlign.Start)
    .backgroundColor($r('app.color.white'))
  }
}
