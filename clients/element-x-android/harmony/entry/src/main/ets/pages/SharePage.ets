import { RouteArgs } from './model/RouteArgs'
import { ElementTopAppBar } from '../components/TopAppBar/TopAppBar'
import { ElementBackButton } from '../components/BackButton/BackButton'
import { ElementAvatar } from '../components/Avatar/Avatar'
import { ElementSearchBar } from '../components/SearchBar/SearchBar'
import { ElementErrorDialog } from '../components/ErrorDialog/ErrorDialog'
import { ElementProgressDialog } from '../components/ProgressDialog/ProgressDialog'
import { tintFilter } from '../components/IconTint'
import { elementTheme } from '../components/ElementTheme'
import { SharePageViewModel } from './viewmodel/SharePageViewModel'
import { ShareRoom, SharePageParams } from './model/SharePage/ShareRoom'

@Builder
export function SharePageBuilder() { SharePage() }

@ComponentV2
export struct SharePage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: SharePageViewModel = new SharePageViewModel()

  private str(id: Resource): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(id.id) ?? ''
  }
  private back(): void {
    if (this.vm.searchActive) this.vm.toggleSearch()
    else this.pathStack.pop()
  }
  private onShareSuccess(roomIds: string[]): void {
    // LoggedInFlowNode.kt:594-607 pops share and attaches exactly one selected room.
    this.pathStack.pop()
    if (roomIds.length === 1) {
      this.pathStack.pushPathByName('LoadingRoomPage', { roomIdOrAlias: roomIds[0] } as RouteArgs)
    }
  }

  @Builder
  private backButton() { ElementBackButton({ uiOnClick: () => this.back() }) }

  @Builder
  private sendButton() {
    Text($r('app.string.action_send')).fontSize(17)
      .fontColor($r('app.color.compound_text_action_primary'))
      .opacity(this.vm.selectedIds.length > 0 ? 1 : 0.4)
      .padding({ left: 12, right: 12, top: 10, bottom: 10 })
      .onClick(() => this.vm.send((roomIds: string[]) => this.onShareSuccess(roomIds)))
  }

  @Builder
  private selectedRoom(room: ShareRoom) {
    Column({ space: 4 }) {
      Stack({ alignContent: Alignment.TopEnd }) {
        ElementAvatar({ avatarData: { id: room.roomId, name: room.name, url: room.avatarUrl, size: 52 },
          avatarType: 'Room', forcedAvatarSize: 52 })
        Image($r('app.media.ic_compound_close')).width(20).height(20).supportSvg2(true)
          .colorFilter(tintFilter($r('app.color.compound_icon_primary')))
          .backgroundColor($r('app.color.compound_bg_canvas_default')).borderRadius(12)
      }
      Text(room.name || this.str($r('app.string.common_no_room_name'))).fontSize(14)
        .fontColor($r('app.color.compound_text_primary')).maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
    }.width(76).alignItems(HorizontalAlign.Center)
      .onClick(() => this.vm.toggleRoom(room.roomId))
  }

  @Builder
  private roomRow(room: ShareRoom) {
    Row() {
      ElementAvatar({ avatarData: { id: room.roomId, name: room.name, url: room.avatarUrl, size: 36 },
        avatarType: 'Room', forcedAvatarSize: 36 })
      Column({ space: 4 }) {
        Text(room.name || this.str($r('app.string.common_no_room_name')))
          .fontSize(17).fontColor($r('app.color.compound_text_primary'))
          .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        if (room.canonicalAlias || (room.isDm && room.otherUserId)) {
          Text(room.canonicalAlias || room.otherUserId || '')
            .fontSize(14).fontColor($r('app.color.compound_text_secondary'))
            .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        }
      }.layoutWeight(1).alignItems(HorizontalAlign.Start)
        .padding({ left: 12, right: 4, top: 4, bottom: 4 })
      Checkbox({ name: room.roomId, group: 'share-room-select' })
        .select(this.vm.isSelected(room.roomId))
        .enabled(this.vm.isSelected(room.roomId) || this.vm.selectedIds.length < this.vm.maxRooms)
        .hitTestBehavior(HitTestMode.None)
    }.width('100%').constraintSize({ minHeight: 56 })
      .padding({ left: 16, right: 4 }).onClick(() => this.vm.toggleRoom(room.roomId))
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        Column() {
          ElementTopAppBar({ titleStr: this.str($r('app.string.common_send_to')),
            navigationIcon: () => { this.backButton() }, actions: () => { this.sendButton() } })
          ElementSearchBar({ placeHolderTitle: this.str($r('app.string.action_search')),
            queryState: this.vm.query, active: this.vm.searchActive, showBackButton: false,
            onActiveChange: (active: boolean) => {
              if (active !== this.vm.searchActive) this.vm.toggleSearch()
            }, onQueryChange: (value: string) => this.vm.setQuery(value) })
          if (this.vm.selectedIds.length > 0) {
            Scroll() {
              Row({ space: 32 }) {
                ForEach(this.vm.selectedRooms(), (room: ShareRoom) => {
                  this.selectedRoom(room)
                }, (room: ShareRoom) => [room.roomId, room.name, room.avatarUrl ?? ''].join(':'))
              }.padding({ left: 16, right: 16, top: 16, bottom: 16 })
            }.scrollable(ScrollDirection.Horizontal).width('100%').align(Alignment.Start)
          } else if (!this.vm.searchActive) {
            Column().height(20)
          }
          if (this.vm.searchActive && this.vm.visibleRooms().length === 0) {
            Text($r('app.string.common_no_results')).fontSize(17)
              .fontColor($r('app.color.compound_text_secondary'))
              .width('100%').textAlign(TextAlign.Center).margin({ top: 24 })
          }
          List() {
            ForEach(this.vm.visibleRooms(), (room: ShareRoom) => {
              ListItem() {
                Column() {
                  this.roomRow(room)
                  Divider().width('100%')
                }
              }
            }, (room: ShareRoom) => [room.roomId, room.name, room.avatarUrl ?? '',
              room.canonicalAlias ?? '', room.otherUserId ?? '', String(room.isDm),
              String(this.vm.isSelected(room.roomId))].join(':'))
          }.width('100%').layoutWeight(1)
        }.width('100%').height('100%')
        if (this.vm.shareState === 'progress') {
          ElementProgressDialog({ text: this.str($r('app.string.action_send')) })
        }
        if (this.vm.shareState === 'error') {
          ElementErrorDialog({ content: this.str($r('app.string.error_unknown')),
            onDismiss: () => this.vm.clearError() })
        }
      }.width('100%').height('100%')
    }.hideTitleBar(true).backgroundColor(elementTheme.canvas())
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack
        const params = ctx.pathInfo.param as SharePageParams
        if (params) this.vm.load(params)
      })
  }
}
