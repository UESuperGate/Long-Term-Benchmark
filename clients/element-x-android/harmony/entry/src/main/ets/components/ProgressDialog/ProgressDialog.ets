import { ElementButton } from '../Button/Button'
// Implementation: HomePage
// libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/components/ProgressDialog.kt
@ComponentV2
export struct ElementProgressDialog {
  @Param dismissOutside: boolean = false
  @Param text?: string = undefined
  @Param type?: Object = undefined
  @Param properties?: Object = undefined
  @Param showCancelButton: boolean = false
  @Event onDismissRequest?: () => void
  @BuilderParam content?: () => void

  build() {
    Stack() {
      Row().width('100%').height('100%').backgroundColor($r('app.color.mtrl_scrim_color')).onClick(() => { if (this.dismissOutside) this.onDismissRequest?.() })
      Column({ space: 22 }) {
        if (typeof this.type === 'number') {
          Progress({ value: this.type * 100, type: ProgressType.Ring }).width(40).height(40)
        } else { LoadingProgress().width(40).height(40).color($r('app.color.compound_icon_primary')) }
        if (this.text) { Text(this.text).fontColor($r('app.color.compound_text_primary')) }
        if (this.content) { this.content() }
        if (this.showCancelButton) {
          ElementButton({ text: $r('app.string.action_cancel'), variant: 'Text', uiOnClick: () => this.onDismissRequest?.() })
        }
      }.padding({ left: 38, right: 38, top: 32, bottom: 32 }).borderRadius(8).backgroundColor($r('app.color.compound_bg_canvas_default'))
    }.width('100%').height('100%').hitTestBehavior(HitTestMode.Block)
  }
}
