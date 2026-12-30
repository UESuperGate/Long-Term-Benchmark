import { ElementButton } from '../../../components/Button/Button'

// libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/components/ProgressDialog.kt:55
@ComponentV2
export struct ElementProgressDialog {
  @Param text?: string = undefined
  @Param progress?: number = undefined
  @Param showCancelButton: boolean = false
  @Param canDismiss: boolean = false
  @Event onDismissRequest: () => void = () => {}
  @BuilderParam content?: () => void

  build() {
    // HIT-TEST: blocks-input: the Android progress dialog is modal while an async action runs.
    Stack({ alignContent: Alignment.Center }) {
      Row().width('100%').height('100%').backgroundColor($r('app.color.mtrl_scrim_color'))
        .onClick(() => { if (this.canDismiss) this.onDismissRequest() })
      Column() {
        if (this.progress === undefined) {
          LoadingProgress().width(40).height(40).color($r('app.color.compound_icon_primary'))
        } else {
          Progress({ value: Math.max(0, Math.min(100, this.progress * 100)), total: 100,
            type: ProgressType.Ring }).width(40).height(40)
            .color($r('app.color.compound_icon_primary'))
        }
        if (this.text && this.text.trim().length > 0) {
          Blank().height(22)
          Text(this.text).fontSize(16).fontColor($r('app.color.compound_text_primary'))
            .textAlign(TextAlign.Center)
        }
        if (this.content) { this.content() }
        if (this.showCancelButton) {
          Blank().height(24)
          Row() {
            Blank().layoutWeight(1)
            ElementButton({ text: $r('app.string.action_cancel'), variant: 'Text',
              uiOnClick: () => this.onDismissRequest() })
          }.width('100%')
        }
      }.padding({ top: 38, bottom: 32, left: 40, right: 40 })
        .backgroundColor($r('app.color.compound_bg_subtle_secondary')).borderRadius(8)
        .alignItems(HorizontalAlign.Center)
    }.width('100%').height('100%').hitTestBehavior(HitTestMode.Block)
  }
}
