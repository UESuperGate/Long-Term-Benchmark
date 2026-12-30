import { ElementButton } from '../Button/Button'
// Implementation: MessagesPage
// libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/components/dialogs/TextFieldDialog.kt
@ComponentV2
export struct ElementTextFieldDialog {
  @Param title?: string = undefined
  @Event onSubmit?: (arg0: string) => void
  @Event onDismissRequest?: () => void
  @Param value?: string = undefined
  @Param placeholder?: string = undefined
  @Event validation?: (arg0: string) => boolean
  @Param onValidationErrorMessage?: string = undefined
  @Param autoSelectOnDisplay: boolean = true
  @Param minLines: number = 1
  @Param maxLines?: number = undefined
  @Param content?: string = undefined
  @Param label?: string = undefined
  @Param supportingText?: string = undefined
  @Param keyboardOptions?: Object = undefined
  @Param submitText?: string = undefined
  @Param destructiveSubmit: boolean = false

  @Local input: string = ''
  private selected: boolean = false
  private controller: TextAreaController = new TextAreaController()
  aboutToAppear(): void { this.input = this.value ?? '' }
  build() {
    Stack() {
      Row().width('100%').height('100%').backgroundColor($r('app.color.mtrl_scrim_color')).onClick(() => this.onDismissRequest?.())
      Column({ space: 16 }) {
        Text(this.title).fontSize(22).fontColor($r('app.color.compound_text_primary'))
        if (this.content) { Text(this.content).fontSize(16).fontColor($r('app.color.compound_text_secondary')) }
        if (this.label) { Text(this.label).fontSize(14).fontColor($r('app.color.compound_text_secondary')) }
        TextArea({ text: this.input, placeholder: this.placeholder, controller: this.controller })
          .defaultFocus(true).maxLines(this.maxLines ?? this.minLines).fontColor($r('app.color.compound_text_primary'))
          .backgroundColor($r('app.color.compound_bg_subtle_secondary')).onChange((value) => { this.input = value })
          .onFocus(() => {
            if (this.autoSelectOnDisplay && !this.selected) {
              this.controller.setTextSelection(0, this.input.length)
              this.selected = true
            }
          })
        if (this.validation && !this.validation(this.input)) {
          Text(this.onValidationErrorMessage).fontSize(14).fontColor($r('app.color.compound_text_critical_primary'))
        } else if (this.supportingText) {
          Text(this.supportingText).fontSize(14).fontColor($r('app.color.compound_text_secondary'))
        }
        Row({ space: 8 }) {
          ElementButton({ text: $r('app.string.action_cancel'), variant: 'Text', uiOnClick: () => this.onDismissRequest?.() })
          ElementButton({ text: this.submitText ?? $r('app.string.action_ok'), destructive: this.destructiveSubmit,
            uiEnabled: this.validation?.(this.input) ?? true, uiOnClick: () => this.onSubmit?.(this.input) })
        }.width('100%').justifyContent(FlexAlign.End)
      }.alignItems(HorizontalAlign.Start).padding(24).width('88%').borderRadius(24).backgroundColor($r('app.color.compound_bg_canvas_default_level1'))
    }.width('100%').height('100%')
  }
}
