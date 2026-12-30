import { ElementAvatar } from '../Avatar/Avatar'
import { MatrixUser, UserStatus } from './SelectedUsersRowListModels'
// Implementation: HomePage
// libraries/matrixui/src/main/kotlin/io/element/android/libraries/matrix/ui/components/SelectedUsersRowList.kt
@ComponentV2
export struct ElementSelectedUsersRowList {
  @Param selectedUsers?: MatrixUser[] = undefined
  @Event onUserRemove?: (arg0: MatrixUser) => void
  @Param autoScroll: boolean = false
  @Event canDeselect?: (arg0: MatrixUser) => boolean
  @Param contentPadding?: Padding = undefined

  private scroller: Scroller = new Scroller()
  build() {
    Scroll(this.scroller) {
      Row({ space: 24 }) {
        ForEach(this.selectedUsers ?? [], (user: MatrixUser) => {
          Column() {
            Stack({ alignContent: Alignment.TopEnd }) {
              ElementAvatar({ avatarData: { id: user.userId, name: user.displayName, url: user.avatarUrl, size: 40 } })
              if (!this.canDeselect || this.canDeselect(user)) {
                Image($r('app.media.ic_compound_close')).width(16).height(16).onClick(() => this.onUserRemove?.(user))
              }
            }
            Text(user.displayName ?? user.userId).fontSize(12).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
          }.width(56)
        }, (user: MatrixUser) => JSON.stringify(user))
      }.padding(this.contentPadding ?? {})
    }.scrollable(ScrollDirection.Horizontal).scrollBar(BarState.Off).align(Alignment.Start)
    .onAppear(() => { if (this.autoScroll) this.scroller.scrollEdge(Edge.End) })
  }
}
