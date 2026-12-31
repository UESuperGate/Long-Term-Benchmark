// fragment_post_settings_tags.xml — OutlinedBox TextInputLayout; PostSettingsTheme uses colorPrimaryEditor.
@ComponentV2
export struct TagsInputField {
  @Param value: string = '';
  @Param inputId: string = '';
  @Param controller: TextInputController = new TextInputController();
  @Event onValueChange: (value: string) => void = () => {};
  @Event onEnter: () => void = () => {};
  @Local focused: boolean = false;

  private floating(): boolean {
    return this.focused || this.value.length > 0;
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      Column()
        .width('100%')
        .constraintSize({ minHeight: 56 })
        .borderRadius(4)
        .borderWidth(this.focused ? 2 : 1)
        .borderColor(this.focused ? $r('app.color.colorPrimaryEditor') : $r('app.color.chucker_color_on_surface'))
        .opacity(this.focused ? 1 : 0.38)
        .hitTestBehavior(HitTestMode.None)

      TextArea({ text: this.value, controller: this.controller })
        .id(this.inputId)
        .width('100%')
        .constraintSize({ minHeight: 40 })
        .padding({ left: 16, right: 16, top: 12, bottom: 12 })
        .backgroundColor(Color.Transparent)
        .borderRadius(4)
        .fontSize($r('app.float.text_sz_large'))
        .fontColor($r('app.color.chucker_color_on_surface'))
        .caretColor($r('app.color.colorPrimaryEditor'))
        .accessibilityText($r('app.string.tags_separate_with_commas'))
        .accessibilityDescription($r('app.string.tags_separate_with_commas'))
        .onChange((value: string) => this.onValueChange(value))
        .onFocus(() => {
          this.focused = true;
        })
        .onBlur(() => {
          this.focused = false;
        })
        .onSubmit(() => {
          this.onEnter();
        })

      Row() {
        Text($r('app.string.tags_separate_with_commas'))
          .fontSize(this.floating() ? 12 : 16)
          .lineHeight(this.floating() ? 16 : 24)
          .fontColor(this.focused ? $r('app.color.colorPrimaryEditor') : $r('app.color.chucker_color_on_surface'))
          .opacity(this.focused ? 1 : 0.6)
          .hitTestBehavior(HitTestMode.None)
      }
      .padding({ left: 4, right: 4 })
      .justifyContent(FlexAlign.Start)
      .backgroundColor(this.floating() ? $r('app.color.design_default_color_surface') : Color.Transparent)
      .offset({ x: 12, y: this.floating() ? -8 : 16 })
      .hitTestBehavior(HitTestMode.Transparent)
      .animation({ duration: 167, curve: Curve.FastOutSlowIn })
    }
    .width('100%')
    .constraintSize({ minHeight: 56 })
    .margin({ top: 8 })
  }
}