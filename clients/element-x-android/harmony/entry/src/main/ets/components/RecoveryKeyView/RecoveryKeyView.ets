import { ElementCopiableTextAtom } from '../CopiableTextAtom/CopiableTextAtom'
import { ElementButton } from '../Button/Button'
import { RecoveryKeyViewState } from './RecoveryKeyViewModels'
// Implementation: HomePage
// features/securebackup/impl/src/main/kotlin/io/element/android/features/securebackup/impl/setup/views/RecoveryKeyView.kt
@ComponentV2
export struct ElementRecoveryKeyView {
  @Param state?: RecoveryKeyViewState = undefined
  @Event uiOnClick?: () => void
  @Event onChange?: (arg0: string) => void
  @Event onSubmit?: () => void
  @Event toggleRecoveryKeyVisibility?: (arg0: boolean) => void

  @Local input: string = ''
  build() {
    Column({ space: 8 }) {
      Text($r('app.string.common_recovery_key')).fontColor($r('app.color.compound_text_primary'))
      if (this.state?.inProgress) {
        LoadingProgress().width(24).height(24)
        Text($r('app.string.screen_recovery_key_generating_key'))
      } else if (this.state?.formattedRecoveryKey) {
        ElementCopiableTextAtom({ text: this.state.formattedRecoveryKey }).padding(16).backgroundColor($r('app.color.compound_bg_subtle_secondary')).borderRadius(10)
      } else if (this.state?.recoveryKeyUserStory === 'Confirm') {
        TextInput({ text: this.input, placeholder: $r('app.string.screen_recovery_key_confirm_key_placeholder') })
          .type(this.state?.displayTextFieldContents ? InputType.Normal : InputType.Password)
          .onChange((v: string) => { this.input = v; this.onChange?.(v) }).onSubmit(() => this.onSubmit?.())
      } else {
        ElementButton({ text: this.state?.recoveryKeyUserStory === 'Change' ? $r('app.string.screen_recovery_key_change_generate_key') : $r('app.string.screen_recovery_key_setup_generate_key'),
          uiOnClick: () => this.uiOnClick?.() })
      }
    }.width('100%')
  }
}
