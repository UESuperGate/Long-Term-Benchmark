import { ElementAvatar } from '../Avatar/Avatar'
import { ElementDisplayNameWithStatus } from '../DisplayNameWithStatus/DisplayNameWithStatus'
import { MatrixUser, UserStatus } from './MatrixUserRowModels'
// Implementation: HomePage
// libraries/matrixui/src/main/kotlin/io/element/android/libraries/matrix/ui/components/MatrixUserRow.kt
@ComponentV2
export struct ElementMatrixUserRow {
  @Param matrixUser?: MatrixUser = undefined
  @Param avatarSize?: number = undefined
  @Param verticalSpaceWidth: number = 12
  @BuilderParam trailingContent?: () => void

  build() {
    Row({ space: this.verticalSpaceWidth }) {
      ElementAvatar({ avatarData: { id: this.matrixUser?.userId ?? '', name: this.matrixUser?.displayName, url: this.matrixUser?.avatarUrl, size: this.avatarSize ?? 40 } })
      Column({ space: 4 }) {
        ElementDisplayNameWithStatus({ name: this.matrixUser?.displayName ?? this.matrixUser?.userId, status: this.matrixUser?.rawStatus?.emoji })
        if (this.matrixUser?.displayName) { Text(this.matrixUser.userId).fontSize(14).fontColor($r('app.color.compound_text_secondary')) }
      }.layoutWeight(1).alignItems(HorizontalAlign.Start)
      if (this.trailingContent) { this.trailingContent() }
    }.width('100%')
  }
}
