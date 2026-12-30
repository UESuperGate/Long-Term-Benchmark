import { RouteArgs } from './model/RouteArgs'
import { ElementTopAppBar } from '../components/TopAppBar/TopAppBar'
import { ElementBackButton } from '../components/BackButton/BackButton'
import { ElementAvatar } from '../components/Avatar/Avatar'
import { elementTheme } from '../components/ElementTheme'
import { tintFilter } from '../components/IconTint'
import { RoomDirectoryPageViewModel } from './viewmodel/RoomDirectoryPageViewModel'
import { RoomDirectoryRoom, directoryRoomDescription, directoryRoomName } from './model/RoomDirectoryPage/RoomDirectoryRoom'

@Builder
export function RoomDirectoryPageBuilder() {
  RoomDirectoryPage()
}

@ComponentV2
export struct RoomDirectoryPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: RoomDirectoryPageViewModel = new RoomDirectoryPageViewModel()

  aboutToDisappear(): void { this.vm.dispose() }

  private str(id: Resource): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(id.id) ?? ''
  }

  private openRoom(room: RoomDirectoryRoom): void {
    this.pathStack.pushPathByName('LoadingRoomPage', {
      roomIdOrAlias: room.roomId,
      roomDescription: room,
      trigger: 'RoomDirectory'
    } as RouteArgs)
  }

  @Builder
  private backButton() {
    ElementBackButton({ uiOnClick: () => this.pathStack.pop() })
  }

  @Builder
  private searchField() {
    Row() {
      TextInput({ text: this.vm.query, placeholder: $r('app.string.action_search') })
        .fontSize(17).fontColor($r('app.color.compound_text_primary'))
        .placeholderColor($r('app.color.compound_text_secondary'))
        .backgroundColor(Color.Transparent).enterKeyType(EnterKeyType.Search)
        .onChange((value: string) => this.vm.search(value))
        .onSubmit(() => this.getUIContext().getFocusController().clearFocus())
        .layoutWeight(1)
      if (this.vm.query.length > 0) {
        Image($r('app.media.ic_compound_close')).width(24).height(24).supportSvg2(true)
          .colorFilter(tintFilter($r('app.color.compound_icon_secondary')))
          .accessibilityText($r('app.string.action_clear'))
          .accessibilityDescription($r('app.string.action_clear'))
          .onClick(() => this.vm.search(''))
      } else {
        Image($r('app.media.ic_compound_search')).width(24).height(24).supportSvg2(true)
          .colorFilter(tintFilter($r('app.color.compound_icon_secondary')))
          .accessibilityText($r('app.string.action_search'))
          .accessibilityDescription($r('app.string.action_search'))
      }
    }.width('100%').backgroundColor(Color.Transparent)
      .border({ width: { bottom: 1 }, color: $r('app.color.compound_border_interactive_secondary') })
  }

  @Builder
  private roomRow(room: RoomDirectoryRoom) {
    Row() {
      ElementAvatar({ avatarData: { id: room.roomId, name: room.name, url: room.avatarUrl, size: 36 },
        avatarType: 'Room', forcedAvatarSize: 36 })
      Column() {
        Text(directoryRoomName(room)).fontSize(17).fontColor($r('app.color.compound_text_primary'))
          .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        Text(directoryRoomDescription(room)).fontSize(14).fontColor($r('app.color.compound_text_secondary'))
          .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
      }.layoutWeight(1).alignItems(HorizontalAlign.Start).padding({ left: 16, right: 16 })
    }.width('100%').padding({ left: 16, top: 12, bottom: 12 }).onClick(() => this.openRoom(room))
  }

  build() {
    NavDestination() {
      Column() {
        ElementTopAppBar({ titleStr: this.str($r('app.string.screen_room_directory_search_title')),
          navigationIcon: (): void => this.backButton() })
        this.searchField()
        List() {
          ForEach(this.vm.rooms, (room: RoomDirectoryRoom) => {
            ListItem() { this.roomRow(room) }
          }, (room: RoomDirectoryRoom) => JSON.stringify(room))
          if (this.vm.error) {
            ListItem() {
              Text($r('app.string.error_unknown')).fontSize(17)
                .fontColor($r('app.color.compound_text_secondary')).padding(16)
            }
          } else if (this.vm.rooms.length === 0 && !this.vm.hasMoreToLoad && !this.vm.loading) {
            ListItem() {
              Text($r('app.string.common_no_results')).fontSize(17)
                .fontColor($r('app.color.compound_text_secondary')).padding(16)
            }
          }
          if (this.vm.hasMoreToLoad) {
            ListItem() {
              Row() { LoadingProgress().width(24).height(24) }
                .width('100%').justifyContent(FlexAlign.Center).padding(24)
                .onAppear(() => this.vm.loadMore())
            }
          }
        }.width('100%').layoutWeight(1)
      }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
    }.hideTitleBar(true).backgroundColor(elementTheme.canvas())
      .onReady((ctx: NavDestinationContext) => { this.pathStack = ctx.pathStack })
  }
}
