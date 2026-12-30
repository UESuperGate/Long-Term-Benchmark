import { ElementAvatar } from '../Avatar/Avatar'
import { ElementRoomPreviewTitleAtom } from '../RoomPreviewTitleAtom/RoomPreviewTitleAtom'
import { ElementCopiableTextAtom } from '../CopiableTextAtom/CopiableTextAtom'
import { ElementSpaceInfoRow } from '../SpaceInfoRow/SpaceInfoRow'
import { ElementSpaceMembersView } from '../SpaceMembersView/SpaceMembersView'
import { ElementRoomPreviewDescriptionAtom } from '../RoomPreviewDescriptionAtom/RoomPreviewDescriptionAtom'
import { ElementRoomPreviewOrganism } from '../RoomPreviewOrganism/RoomPreviewOrganism'
import { AvatarData, MatrixUser, UserStatus } from './SpaceHeaderViewModels'
// Implementation: HomePage
// libraries/matrixui/src/main/kotlin/io/element/android/libraries/matrix/ui/components/SpaceHeaderView.kt
@ComponentV2
export struct ElementSpaceHeaderView {
  @Param avatarData?: AvatarData = undefined
  @Param name?: string = undefined
  @Param alias?: string = undefined
  @Param topic?: string = undefined
  @Param uiVisibility?: Object = undefined
  @Param heroes?: MatrixUser[] = undefined
  @Param numberOfMembers?: number = undefined
  @Param topicMaxLines?: number = undefined
  @Event onTopicClick?: (arg0: string) => void

  @LocalBuilder
  avatar() { ElementAvatar({ avatarData: this.avatarData, avatarType: 'Space' }) }
  @LocalBuilder
  heading() { ElementRoomPreviewTitleAtom({ title: this.name ?? $r('app.string.common_no_space_name') }) }
  @LocalBuilder
  subtitle() {
    Column({ space: 8 }) {
      if (this.alias) { ElementCopiableTextAtom({ text: this.alias }) }
      if (typeof this.uiVisibility === 'string') { ElementSpaceInfoRow({ leftText: this.uiVisibility }) }
    }
  }
  @LocalBuilder
  members() { ElementSpaceMembersView({ heroes: this.heroes, numberOfMembers: this.numberOfMembers }) }
  @LocalBuilder
  description() {
    if (this.topic) { ElementRoomPreviewDescriptionAtom({ description: this.topic, maxLines: this.topicMaxLines ?? 32 }).onClick(() => this.onTopicClick?.(this.topic ?? '')) }
  }
  build() {
    ElementRoomPreviewOrganism({ avatar: this.avatar, title: this.heading, subtitle: this.subtitle, description: this.description,
      memberCount: this.members }).padding(24)
  }
}
