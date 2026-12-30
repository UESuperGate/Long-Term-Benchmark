import { ElementAvatar } from '../Avatar/Avatar'
import { ElementRedIndicatorAtom } from '../RedIndicatorAtom/RedIndicatorAtom'
import { ElementSpaceInfoRow } from '../SpaceInfoRow/SpaceInfoRow'
import { SpaceRoom, MatrixUser } from './SpaceRoomItemViewModels'
// Implementation: HomePage
// libraries/matrixui/src/main/kotlin/io/element/android/libraries/matrix/ui/components/SpaceRoomItemView.kt
@ComponentV2
export struct ElementSpaceRoomItemView {
  @Param spaceRoom?: SpaceRoom = undefined
  @Param showUnreadIndicator?: boolean = undefined
  @Param hideAvatars?: boolean = undefined
  @Event uiOnClick?: () => void
  @Event onLongClick?: () => void
  @BuilderParam trailingAction?: () => void
  @BuilderParam bottomAction?: () => void

  build() {
    Column({ space: 12 }) {
      Row({ space: 16 }) {
        ElementAvatar({ avatarType: this.spaceRoom?.roomType, hideImage: this.hideAvatars ?? false,
          avatarData: { id: String(this.spaceRoom?.roomId ?? ''), name: this.spaceRoom?.displayName, size: 40, url: this.spaceRoom?.avatarUrl } })
        Column({ space: 4 }) {
          Row({ space: 4 }) {
            Text(this.spaceRoom?.displayName ?? '').fontColor($r('app.color.compound_text_primary')).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
            if (this.showUnreadIndicator) { ElementRedIndicatorAtom({ color: $r('app.color.compound_icon_accent_tertiary') }) }
          }
          ElementSpaceInfoRow({ leftText: this.spaceRoom?.canonicalAlias, rightText: String(this.spaceRoom?.numJoinedMembers ?? 0), iconVector: $r('app.media.ic_compound_user_profile') })
          if (this.spaceRoom?.topic) { Text(this.spaceRoom.topic).fontColor($r('app.color.compound_text_secondary')).fontSize(14).maxLines(1) }
        }.alignItems(HorizontalAlign.Start).layoutWeight(1)
        if (this.trailingAction) { this.trailingAction() }
      }.width('100%')
      if (this.bottomAction) { this.bottomAction() }
    }.padding({ left: 16, right: 16, top: 12, bottom: 12 })
    .gesture(GestureGroup(GestureMode.Exclusive, LongPressGesture().onAction(() => this.onLongClick?.()), TapGesture().onAction(() => this.uiOnClick?.())))
  }
}
