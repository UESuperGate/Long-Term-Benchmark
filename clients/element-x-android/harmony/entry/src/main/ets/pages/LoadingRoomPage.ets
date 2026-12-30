import { ElementBackButton } from '../components/BackButton/BackButton'
import { ElementTopAppBar } from '../components/TopAppBar/TopAppBar'
import { ElementDelayedVisibility } from '../components/DelayedVisibility/DelayedVisibility'
import { elementTheme } from '../components/ElementTheme'
import { LoadingRoomParams } from './model/LoadingRoomPage/LoadingRoomParams'
import { LoadingRoomPageViewModel } from './viewmodel/LoadingRoomPageViewModel'

@Builder
export function LoadingRoomPageBuilder() {
  LoadingRoomPage()
}

@ComponentV2
export struct LoadingRoomPage {
  private pathStack: NavPathStack = new NavPathStack()
  private params: LoadingRoomParams = {}
  @Local vm: LoadingRoomPageViewModel = new LoadingRoomPageViewModel()

  @Builder
  navigationIcon() {
    ElementBackButton({ uiOnClick: () => {
      this.vm.cancel()
      this.pathStack.pop()
    } })
  }

  @Builder
  progress() {
    LoadingProgress().width(40).height(40).color($r('app.color.compound_bg_action_primary_rest'))
  }

  build() {
    NavDestination() {
      Column() {
        ElementTopAppBar({ navigationIcon: () => { this.navigationIcon() } })
        Stack({ alignContent: Alignment.Center }) {
          if (this.vm.failed) {
            Text($r('app.string.error_unknown'))
              .fontSize(14).fontWeight(FontWeight.Normal).lineHeight(20).letterSpacing(0.25)
              .fontColor($r('app.color.compound_text_secondary'))
          } else {
            ElementDelayedVisibility({ block: this.progress })
          }
        }.width('100%').layoutWeight(1).padding(16)
      }.width('100%').height('100%')
    }
    .hideTitleBar(true)
    .backgroundColor(elementTheme.canvas())
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
      this.params = (ctx.pathInfo.param as LoadingRoomParams) ?? {}
    })
    .onShown(() => {
      this.vm.load(this.params, (room) => {
        if (room.isSpace) {
          this.pathStack.replacePathByName('SpacePage', room, false)
        } else {
          room.eventId = this.params.eventId
          this.pathStack.replacePathByName('MessagesPage', room, false)
        }
      })
    })
    .onWillHide(() => this.vm.cancel())
  }
}
