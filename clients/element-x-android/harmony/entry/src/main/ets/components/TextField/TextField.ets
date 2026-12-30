// Implementation: HomePage
// libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/theme/components/TextField.kt
@ComponentV2
export struct ElementTextField {
  @Param value?: string = undefined
  @Event onValueChange?: (arg0: string) => void
  @Param label?: string = undefined
  @Param supportingText?: string = undefined
  @Param placeholder?: string = undefined
  @BuilderParam leadingIcon?: () => void
  @BuilderParam trailingIcon?: () => void
  @Param validity?: Object = undefined
  @Param uiEnabled: boolean = true
  @Param readOnly: boolean = false
  @Param singleLine: boolean = false
  @Param maxLines?: number = undefined
  @Param minLines: number = 1
  @Param keyboardOptions?: Object = undefined
  @Param keyboardActions?: Object = undefined
  @Param visualTransformation?: Object = undefined
  @Param interactionSource?: Object = undefined
  @Event onTextLayout?: (arg0: Object) => void

  @Local focused: boolean = false
  build() {
    Column({ space: 4 }) {
      if (this.label) { Text(this.label).fontSize(14).fontColor($r('app.color.compound_text_primary')) }
      Row({ space: 8 }) {
        if (this.leadingIcon) { this.leadingIcon() }
        if (this.singleLine || this.visualTransformation === 'Password') {
          TextInput({ text: this.value, placeholder: this.placeholder }).layoutWeight(1).padding(0).backgroundColor(Color.Transparent)
            .type(this.visualTransformation === 'Password' ? InputType.Password : InputType.Normal)
            .onChange((s: string) => this.onValueChange?.(s)).enabled(!this.readOnly)
        } else {
          TextArea({ text: this.value, placeholder: this.placeholder }).layoutWeight(1).padding(0).maxLines(this.maxLines ?? 2147483647)
            .backgroundColor(Color.Transparent).onChange((s: string) => this.onValueChange?.(s)).enabled(!this.readOnly)
        }
        if (this.trailingIcon) { this.trailingIcon() }
      }.padding({ left: 16, right: 16, top: 8, bottom: 8 }).borderRadius(8).width('100%')
      .border({ radius: 8, width: this.focused ? 2 : 1, color: this.validity === 'Error' ? $r('app.color.compound_border_critical_primary') : this.focused ? $r('app.color.compound_border_focused') : $r('app.color.compound_border_interactive_secondary') })
      .onFocus(() => { this.focused = true }).onBlur(() => { this.focused = false })
      if (this.supportingText) { Text(this.supportingText).fontSize(12).fontColor(this.validity === 'Error' ? $r('app.color.compound_text_critical_primary') : $r('app.color.compound_text_secondary')) }
    }.alignItems(HorizontalAlign.Start).width('100%').enabled(this.uiEnabled)
  }
}
