import { ElementButton } from '../Button/Button'
// libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/atomic/molecules/InviteButtonsRowMolecule.kt
@ComponentV2
export struct ElementInviteButtonsRowMolecule {
  @Event onAcceptClick: () => void = () => {}
  @Event onDeclineClick: () => void = () => {}
  @Param declineText: ResourceStr = $r('app.string.action_decline')
  @Param acceptText: ResourceStr = $r('app.string.action_accept')

  build() {
    Row({ space: 12 }) {
      Row() {
        ElementButton({ fullWidth: true, text: this.declineText, variant: 'Outlined', uiSize: 'MediumLowPadding', uiOnClick: this.onDeclineClick })
      }.layoutWeight(1)
      Row() {
        ElementButton({ fullWidth: true, text: this.acceptText, uiSize: 'MediumLowPadding', uiOnClick: this.onAcceptClick })
      }.layoutWeight(1)
    }.width('100%')
  }
}
