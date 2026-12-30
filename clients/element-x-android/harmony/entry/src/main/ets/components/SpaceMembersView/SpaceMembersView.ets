import { ElementAvatar } from '../Avatar/Avatar'
import { ElementMembersCountMolecule } from '../MembersCountMolecule/MembersCountMolecule'
import { MatrixUser, UserStatus } from './SpaceMembersViewModels'
// Implementation: HomePage
// libraries/matrixui/src/main/kotlin/io/element/android/libraries/matrix/ui/components/SpaceMembersView.kt
@ComponentV2
export struct ElementSpaceMembersView {
  @Param heroes?: MatrixUser[] = undefined
  @Param numberOfMembers?: number = undefined

  build() {
    Row({ space: 4 }) {
      ForEach((this.heroes ?? []).slice(0,3), (user: MatrixUser) => {
        ElementAvatar({ avatarData: { id: user.userId, name: user.displayName, url: user.avatarUrl, size: 24 } })
      }, (user: MatrixUser) => JSON.stringify(user))
      ElementMembersCountMolecule({ memberCount: this.numberOfMembers })
    }
  }
}
