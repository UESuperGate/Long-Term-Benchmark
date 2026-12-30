import { ElementAvatar } from '../Avatar/Avatar'
import { ElementButton } from '../Button/Button'
import { tintFilter } from '../IconTint'
import { AvatarData } from './ComposerAlertMoleculeModels'
// Implementation: MessagesPage
// libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/atomic/molecules/ComposerAlertMolecule.kt
@ComponentV2
export struct ElementComposerAlertMolecule {
  @Param avatar?: AvatarData = undefined
  @Param content?: string = undefined
  @Event onSubmitClick?: () => void
  @Param level?: Object = undefined
  @Param showIcon: boolean = false
  @Param submitText?: string = undefined


  build() {
    Column({ space: 16 }) {
      Row({ space: 16 }) {
        if (this.avatar) {
          ElementAvatar({ avatarData: this.avatar })
        } else if (this.showIcon) {
          Image($r('app.media.ic_compound_info_solid')).width(24).height(24).supportSvg2(true)
            .colorFilter(tintFilter(this.level === 'Critical' ? $r('app.color.compound_icon_critical_primary') : $r('app.color.compound_icon_info_primary')))
        }
        Text(this.content).fontSize(14).fontColor(this.level === 'Critical' ? $r('app.color.compound_text_critical_primary') : $r('app.color.compound_text_primary')).layoutWeight(1)
      }.width('100%')
      if (this.submitText) {
        ElementButton({ text: this.submitText, fullWidth: true, uiOnClick: () => this.onSubmitClick?.() })
      }
    }.width('100%').padding({ top: 16, left: 16, right: 16, bottom: 8 })
      .borderWidth({ top: 1 }).borderColor(this.level === 'Critical' ? $r('app.color.compound_border_critical_subtle') : $r('app.color.compound_border_info_subtle'))
  }
}
