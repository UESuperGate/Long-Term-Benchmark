import { tintFilter } from '../IconTint'
import { pasteboard } from '@kit.BasicServicesKit'
// Implementation: HomePage
// libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/atomic/atoms/CopiableTextAtom.kt
@ComponentV2
export struct ElementCopiableTextAtom {
  @Param text?: string = undefined
  @Param copiable: boolean = true

  build() {
    Row({ space: 4 }) {
      Text(this.text ?? '').fontColor($r('app.color.compound_text_secondary')).copyOption(this.copiable ? CopyOptions.LocalDevice : CopyOptions.None)
      if (this.copiable) {
        Image($r('app.media.ic_compound_copy')).width(16).height(16).accessibilityText($r('app.string.action_copy')).accessibilityDescription($r('app.string.action_copy')).supportSvg2(true).colorFilter(tintFilter($r('app.color.compound_icon_secondary')))
          .onClick(() => { pasteboard.getSystemPasteboard().setData(pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, this.text ?? '')) })
      }
    }
  }
}
