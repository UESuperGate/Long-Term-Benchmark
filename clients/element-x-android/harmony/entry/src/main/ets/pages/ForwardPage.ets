import { ElementAvatar } from '../components/Avatar/Avatar'
import { ElementBackButton } from '../components/BackButton/BackButton'
import { ElementButton } from '../components/Button/Button'
import { elementTheme } from '../components/ElementTheme'
import { ElementHorizontalDivider } from '../components/HorizontalDivider/HorizontalDivider'
import { tintFilter } from '../components/IconTint'
import { ElementSearchBar } from '../components/SearchBar/SearchBar'
import { ElementTopAppBar } from '../components/TopAppBar/TopAppBar'
import { ElementProgressDialog } from './components/ProgressDialog/ProgressDialog'
import { ElementAsyncActionErrorDialog } from './components/ErrorDialog8/ErrorDialog8'
import { ForwardParams, ForwardRoom } from './model/ForwardPage/ForwardRoom'
import { LoadingRoomParams } from './model/LoadingRoomPage/LoadingRoomParams'
import { ForwardPageViewModel } from './viewmodel/ForwardPageViewModel'

@Builder
export function ForwardPageBuilder() {
  ForwardPage()
}

@ComponentV2
export struct ForwardPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: ForwardPageViewModel = new ForwardPageViewModel()
  @Local leaving: boolean = false

  private back(): void {
    if (this.vm.failed) {
      this.vm.failed = false
    } else if (this.vm.sending || this.leaving) {
      return
    } else if (this.vm.active) {
      this.vm.search(false)
      this.getUIContext().getFocusController().clearFocus()
    } else {
      this.leaving = true
      this.pathStack.pop()
    }
  }

  private submit(): void {
    this.vm.send((ids: string[]) => {
      this.leaving = true
      if (ids.length === 1) {
        const target: LoadingRoomParams = { roomId: ids[0] }
        this.pathStack.replacePathByName('LoadingRoomPage', target)
      } else {
        this.pathStack.pop()
      }
    })
  }

  @Builder
  backButton() {
    ElementBackButton({ uiEnabled: !this.leaving, uiOnClick: () => this.back() })
  }

  @Builder
  sendButton() {
    ElementButton({
      variant: 'Text', text: $r('app.string.action_send'),
      uiEnabled: this.vm.selected.length > 0 && !this.vm.sending,
      uiOnClick: () => this.submit()
    })
  }

  @Builder
  avatar(room: ForwardRoom, size: number) {
    ElementAvatar({
      avatarData: { id: room.roomId, name: room.name, size: size, url: room.avatarUrl },
      avatarType: 'Room'
    })
  }

  @Builder
  selectedRooms() {
    Scroll() {
      Row({ space: 32 }) {
        ForEach(this.vm.selected, (room: ForwardRoom) => {
          Column() {
            Stack({ alignContent: Alignment.TopEnd }) {
              this.avatar(room, 56)
              Image($r('app.media.ic_compound_close')).width(20).height(20).padding(2)
                .supportSvg2(true).colorFilter(tintFilter($r('app.color.compound_icon_on_solid_primary')))
                .backgroundColor($r('app.color.compound_bg_action_primary_rest')).borderRadius(10)
                .outline({ width: 2, color: elementTheme.canvas(), radius: 12 })
                .accessibilityText($r('app.string.action_remove'))
          .accessibilityDescription(room.name ?? room.canonicalAlias ?? 'Room')
                .onClick(() => this.vm.toggle(room))
            }
            Text(room.name ?? '#').maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
              .fontSize(14).lineHeight(20).fontColor($r('app.color.compound_text_secondary'))
          }.width(56)
        }, (room: ForwardRoom) => JSON.stringify(room))
      }.padding(16)
    }.scrollable(ScrollDirection.Horizontal).scrollBar(BarState.Off).width('100%').align(Alignment.TopStart)
  }

  @Builder
  roomRow(room: ForwardRoom) {
    Column() {
      Row() {
        this.avatar(room, 36)
        Column() {
          Text(room.name ?? $r('app.string.common_no_room_name'))
            .fontSize(16).fontStyle(room.name === undefined ? FontStyle.Italic : FontStyle.Normal)
            .fontColor($r('app.color.compound_text_primary')).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
          if (room.canonicalAlias || room.dmUserId) {
            Text(room.canonicalAlias ?? room.dmUserId).fontSize(14)
              .fontColor($r('app.color.compound_text_secondary')).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
          }
        }.alignItems(HorizontalAlign.Start).layoutWeight(1).padding({ left: 12, right: 4, top: 4, bottom: 4 })
        Checkbox().shape(CheckBoxShape.ROUNDED_SQUARE).select(this.vm.checked(room))
          .selectedColor($r('app.color.compound_bg_action_primary_rest')).width(20).height(20).margin(14)
          .enabled(this.vm.selectable(room)).hitTestBehavior(HitTestMode.None)
      }.width('100%').constraintSize({ minHeight: 56 }).padding({ left: 16, right: 4 })
      .onClick(() => this.vm.toggle(room))
      ElementHorizontalDivider()
    }
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
      Column() {
        ElementTopAppBar({
          titleStr: this.getUIContext().getHostContext()?.resourceManager.getStringSync($r('app.string.common_forward_message').id),
          navigationIcon: () => { this.backButton() }, actions: () => { this.sendButton() }
        })
        ElementSearchBar({
          active: this.vm.active, queryState: this.vm.query, showBackButton: false,
          onActiveChange: (active: boolean) => this.vm.search(active),
          onQueryChange: (value: string) => { this.vm.query = value }
        }).padding({ left: this.vm.active ? 0 : 16 })
        if (!this.vm.active) {
          if (this.vm.selected.length) {
            this.selectedRooms()
          } else {
            Blank().height(20).flexGrow(0)
          }
        }
        if (this.vm.active && this.vm.results().length === 0) {
          Text($r('app.string.common_no_results')).fontColor($r('app.color.compound_text_secondary'))
            .textAlign(TextAlign.Center).width('100%').margin({ top: 80 })
        } else {
          List() {
            if (this.vm.active && this.vm.selected.length) {
              ListItem() { this.selectedRooms() }
            }
            ForEach(this.vm.results(), (room: ForwardRoom) => {
              ListItem() { this.roomRow(room) }
            }, (room: ForwardRoom) => JSON.stringify(room) + String(this.vm.checked(room)) + String(this.vm.selectable(room)))
          }.width('100%').layoutWeight(1)
        }
      }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
      .background(elementTheme.canvas(), { ignoresLayoutSafeAreaEdges: [LayoutSafeAreaEdge.TOP, LayoutSafeAreaEdge.BOTTOM] })
      if (this.vm.sending) { ElementProgressDialog({}) }
      if (this.vm.failed) {
        ElementAsyncActionErrorDialog({ title: this.getUIContext().getHostContext()?.resourceManager.getStringSync(
          $r('app.string.common_something_went_wrong').id) ?? '',
          content: this.getUIContext().getHostContext()?.resourceManager.getStringSync(
            $r('app.string.error_unknown').id) ?? '',
          onErrorDismiss: () => { this.vm.failed = false } })
      }
      }.width('100%').height('100%').hitTestBehavior(HitTestMode.Transparent)
    }.hideTitleBar(true).backgroundColor(elementTheme.canvas())
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
      this.vm.init((ctx.pathInfo.param as ForwardParams) ?? {})
    })
    .onBackPressed(() => {
      this.back()
      return true
    })
  }
}
