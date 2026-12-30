import { ElementButton } from '../Button/Button'
// Implementation: HomePage
// libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/theme/components/AlertDialogContent.kt
@ComponentV2
export struct ElementAlertDialogContent {
  @Param content?: string = undefined
  @Param submitText?: string = undefined
  @Event onSubmitClick?: () => void
  @Param title?: string = undefined
  @BuilderParam subtitle?: () => void
  @Param destructiveSubmit: boolean = false
  @Param cancelText?: string = undefined
  @Event onCancelClick?: () => void
  @Param thirdButtonText?: string = undefined
  @Event onThirdButtonClick?: () => void
  @Param applyPaddingToContents: boolean = true
  @BuilderParam icon?: () => void

  build() {
    Column({ space: 16 }) {
      if (this.icon) { this.icon() }
      if (this.title) { Text(this.title).fontSize(20).fontWeight(FontWeight.Bold).fontColor($r('app.color.compound_text_primary')) }
      if (this.content) { Text(this.content).fontSize(16).fontColor($r('app.color.compound_text_primary')) }
      if (this.subtitle) { this.subtitle() }
      Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.End }) {
        if (this.thirdButtonText) { ElementButton({ text: this.thirdButtonText, variant: 'Text', uiOnClick: () => this.onThirdButtonClick?.() }) }
        if (this.cancelText) { ElementButton({ text: this.cancelText, variant: 'Text', uiOnClick: () => this.onCancelClick?.() }) }
        ElementButton({ text: this.submitText ?? $r('app.string.action_ok'), destructive: this.destructiveSubmit, uiOnClick: () => this.onSubmitClick?.() })
      }.width('100%')
    }.width('100%').constraintSize({ minWidth: 280, maxWidth: 560 }).alignItems(HorizontalAlign.Start)
    .padding(this.applyPaddingToContents ? 24 : 0).backgroundColor($r('app.color.compound_bg_canvas_default')).borderRadius(12)
  }
}
