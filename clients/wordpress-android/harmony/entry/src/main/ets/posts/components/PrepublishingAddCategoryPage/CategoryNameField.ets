// add_category.xml:18-31 — TextInputLayout.OutlinedBox with a floating hint.
@ComponentV2
export struct CategoryNameField {
  @Param value: string = '';
  @Param inputId: string = '';
  @Param controller: TextInputController = new TextInputController();
  @Event onValueChange: (value: string) => void = () => {};
  @Local focused: boolean = false;

  private floating(): boolean {
    return this.focused || this.value.length > 0;
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      // Box outline: 1dp colorOnSurface 38%, 2dp colorPrimary while focused, 4dp corners
      Column()
        .width('100%')
        .height('100%')
        .borderRadius(4)
        .borderWidth(this.focused ? 2 : 1)
        .borderColor(this.focused ? $r('app.color.colorPrimary') : $r('app.color.chucker_color_on_surface'))
        .opacity(this.focused ? 1 : 0.38)
        .hitTestBehavior(HitTestMode.None)

      TextInput({ text: this.value, controller: this.controller })
        .id(this.inputId)
        .width('100%')
        .height('100%')
        .padding({ left: 16, right: 16, top: 0, bottom: 0 })
        .backgroundColor(Color.Transparent)
        .borderRadius(4)
        .fontSize(16)
        .fontColor($r('app.color.chucker_color_on_surface'))
        .caretColor($r('app.color.colorPrimary'))
        .accessibilityText($r('app.string.category_name'))
        .accessibilityDescription($r('app.string.category_name'))
        .onChange((value: string) => this.onValueChange(value))
        .onFocus(() => {
          this.focused = true;
        })
        .onBlur(() => {
          this.focused = false;
        })

      // Hint: 16sp inside the box, 12sp over the outline when floating. The sheet colour cuts the outline.
      Row() {
        Text($r('app.string.category_name'))
          .fontSize(this.floating() ? 12 : 16)
          .lineHeight(this.floating() ? 16 : 24)
          .fontColor(this.focused ? $r('app.color.colorPrimary') : $r('app.color.chucker_color_on_surface'))
          .opacity(this.focused ? 1 : 0.6)
          .hitTestBehavior(HitTestMode.None)
      }
      .padding({ left: 4, right: 4 })
      .backgroundColor(this.floating() ? $r('app.color.bottom_bar_notification_badge') : Color.Transparent)
      .offset({ x: 12, y: this.floating() ? -8 : 16 })
      .hitTestBehavior(HitTestMode.Transparent)
      .animation({ duration: 167, curve: Curve.FastOutSlowIn })
    }
    .width('100%')
    .height(56)
    // TextInputLayout reserves half of the 12sp floating label above the box
    .margin({ top: 8 })
  }
}
