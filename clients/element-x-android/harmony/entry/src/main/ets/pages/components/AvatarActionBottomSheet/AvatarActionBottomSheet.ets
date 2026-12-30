import { tintFilter } from '../../../components/IconTint'

export type AvatarActionType = 'takePhoto' | 'choosePhoto' | 'remove'

@ComponentV2
export struct AvatarActionBottomSheet {
  @Param actions: AvatarActionType[] = []
  @Param isVisible: boolean = true
  @Event onSelectAction?: (action: AvatarActionType) => void
  @Event onDismiss?: () => void

  private title(action: AvatarActionType): Resource {
    switch (action) {
      case 'takePhoto': return $r('app.string.action_take_photo')
      case 'choosePhoto': return $r('app.string.action_choose_photo')
      case 'remove': return $r('app.string.action_remove')
    }
  }
  private icon(action: AvatarActionType): Resource {
    switch (action) {
      case 'takePhoto': return $r('app.media.ic_compound_take_photo')
      case 'choosePhoto': return $r('app.media.ic_compound_image')
      case 'remove': return $r('app.media.ic_compound_delete')
    }
  }
  private choose(action: AvatarActionType): void {
    this.onSelectAction?.(action)
    this.onDismiss?.()
  }
  @Builder
  private actionRow(action: AvatarActionType) {
    Row({ space: 16 }) {
      Image(this.icon(action)).width(24).height(24).supportSvg2(true)
        .colorFilter(tintFilter(action === 'remove' ?
          $r('app.color.compound_icon_critical_primary') : $r('app.color.compound_icon_primary')))
      Text(this.title(action)).fontSize(16)
        .fontColor(action === 'remove' ? $r('app.color.compound_text_critical_primary') :
          $r('app.color.compound_text_primary'))
    }.width('100%').padding({ left: 24, right: 24, top: 16, bottom: 16 })
      .onClick(() => this.choose(action))
  }
  build() {
    if (this.isVisible) {
      Stack({ alignContent: Alignment.Bottom }) {
        Row().width('100%').height('100%').backgroundColor($r('app.color.mtrl_scrim_color'))
          .onClick(() => this.onDismiss?.())
        // HIT-TEST: blocks-input: the modal sheet blocks host actions underneath its rows.
        Column() {
          ForEach(this.actions, (action: AvatarActionType) => {
            this.actionRow(action)
          }, (action: AvatarActionType) => action)
        }.width('100%').backgroundColor($r('app.color.compound_bg_canvas_default'))
          .gesture(PanGesture({ direction: PanDirection.Down }).onActionEnd(() => this.onDismiss?.()))
      }.width('100%').height('100%')
    }
  }
}
