import { ElementIconTitleSubtitleMolecule } from '../../../components/IconTitleSubtitleMolecule/IconTitleSubtitleMolecule'
import { ElementMatrixUserRow } from '../../../components/MatrixUserRow/MatrixUserRow'
import { MatrixUser } from '../../../components/MatrixUserRow/MatrixUserRowModels'

@ComponentV2
export struct InvitePeopleConfirmModalDialog {
  @Param users: MatrixUser[] = []
  @Event onDismiss?: () => void
  @Event onInvite?: () => void
  @Event onRemove?: () => void

  private str(id: Resource): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(id.id) ?? ''
  }

  build() {
    Stack({ alignContent: Alignment.Bottom }) {
      Row().width('100%').height('100%').backgroundColor($r('app.color.mtrl_scrim_color'))
        .onClick(() => this.onDismiss?.())
      // HIT-TEST: blocks-input: the modal sheet blocks taps on the dimmed host beneath it.
      Column() {
        ElementIconTitleSubtitleMolecule({
          iconStyle: $r('app.media.ic_compound_user_add_solid'),
          title: this.str(this.users.length === 1 ?
            $r('app.string.screen_invite_users_confirm_dialog_title_one_user') :
            $r('app.string.screen_invite_users_confirm_dialog_title_mutiple_users')),
          subTitle: this.str(this.users.length === 1 ?
            $r('app.string.screen_invite_users_confirm_dialog_subtitle_one_user') :
            $r('app.string.screen_invite_users_confirm_dialog_subtitle_multiple_users'))
        }).padding({ left: 16, right: 16, top: 32, bottom: 16 })
        Scroll() {
          Column() {
            ForEach(this.users, (user: MatrixUser) => {
              ElementMatrixUserRow({ matrixUser: user }).padding({ left: 16, right: 16, top: 8, bottom: 8 })
            }, (user: MatrixUser) => user.userId + ':' + (user.displayName ?? '') + ':' + (user.avatarUrl ?? ''))
          }.width('100%').alignItems(HorizontalAlign.Start)
        }.width('100%').align(Alignment.TopStart).constraintSize({ maxHeight: '50%' })
        Row({ space: 16 }) {
          Button() {
            Row({ space: 8 }) {
              Image($r('app.media.ic_compound_close')).width(20).height(20)
              Text($r('app.string.action_remove'))
            }
          }.layoutWeight(1).backgroundColor($r('app.color.compound_bg_subtle_secondary'))
            .fontColor($r('app.color.compound_text_primary')).onClick(() => this.onRemove?.())
          Button() {
            Row({ space: 8 }) {
              Image($r('app.media.ic_compound_check')).width(20).height(20)
              Text($r('app.string.action_invite'))
            }
          }.layoutWeight(1).onClick(() => this.onInvite?.())
        }.width('100%').padding(16)
      }.width('100%').backgroundColor($r('app.color.compound_bg_canvas_default'))
    }.width('100%').height('100%')
  }
}
