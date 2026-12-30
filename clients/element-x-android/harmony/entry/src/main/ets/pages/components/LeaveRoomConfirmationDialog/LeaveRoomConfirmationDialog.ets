import { ElementConfirmationDialog } from '../../../components/ConfirmationDialog/ConfirmationDialog'
import { ElementProgressDialog } from '../ProgressDialog/ProgressDialog'

export type LeaveRoomConfirmationKind = 'dm' | 'private' | 'lastUser' | 'lastOwner' | 'generic'

// features/leaveroom/impl/src/main/kotlin/io/element/android/features/leaveroom/impl/LeaveRoomView.kt:57
@ComponentV2
export struct ElementLeaveRoomConfirmationDialog {
  @Param kind: LeaveRoomConfirmationKind = 'generic'
  @Param roomId: string = ''
  @Event onLeaveRoom: (roomId: string) => void = () => {}
  @Event onSelectNewOwners: (roomId: string) => void = () => {}
  @Event onDismiss: () => void = () => {}

  private str(id: Resource): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(id.id) ?? ''
  }

  private title(): string {
    return this.str(this.kind === 'lastOwner' ?
      $r('app.string.leave_room_alert_select_new_owner_title') : $r('app.string.action_leave_room'))
  }

  private message(): string {
    if (this.kind === 'dm' || this.kind === 'private') {
      return this.str($r('app.string.leave_room_alert_private_subtitle'))
    }
    if (this.kind === 'lastUser') return this.str($r('app.string.leave_room_alert_empty_subtitle'))
    if (this.kind === 'lastOwner') return this.str($r('app.string.leave_room_alert_select_new_owner_subtitle'))
    return this.str($r('app.string.leave_room_alert_subtitle'))
  }

  build() {
    ElementConfirmationDialog({
      title: this.title(),
      content: this.message(),
      submitText: this.str(this.kind === 'lastOwner' ?
        $r('app.string.leave_room_alert_select_new_owner_action') : $r('app.string.action_leave')),
      destructiveSubmit: this.kind === 'lastOwner',
      onSubmitClick: () => {
        if (this.kind === 'lastOwner') this.onSelectNewOwners(this.roomId)
        else this.onLeaveRoom(this.roomId)
      },
      onDismiss: () => this.onDismiss()
    })
  }
}

// features/leaveroom/impl/src/main/kotlin/io/element/android/features/leaveroom/impl/LeaveRoomView.kt:132
@ComponentV2
export struct ElementLeaveRoomProgressDialog {
  build() {
    ElementProgressDialog({
      text: this.getUIContext().getHostContext()?.resourceManager.getStringSync(
        $r('app.string.common_leaving_room').id) ?? ''
    })
  }
}
