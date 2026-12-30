import { wikiTheme } from '../configuration/WikiTheme'
import { mainShell } from '../launch/MainShell'
import { OnThisDayGameToolbar } from './components/OnThisDayGamePage/OnThisDayGameToolbar'
import { onThisDayGameChrome } from './viewmodel/OnThisDayGamePageViewModel'
import { common } from '@kit.AbilityKit'

interface OnThisDayGameArgs {
  gameStatus?: number
  invokeSource?: string
  wikiSite?: string
  date?: number
  notificationCategory?: string
}

export function finishOnThisDayGame(pathStack: NavPathStack): void {
  if (onThisDayGameChrome.invokeSource.toUpperCase() === 'NOTIFICATION') {
    mainShell.select('HomeFragment')
    pathStack.clear()
  } else {
    pathStack.pop()
  }
}

@Builder
export function OnThisDayGamePageBuilder() {
  OnThisDayGamePage()
}

@ComponentV2
export struct OnThisDayGamePage {
  private pathStack: NavPathStack = new NavPathStack()

  private finishGame(): void {
    finishOnThisDayGame(this.pathStack)
  }

  build() {
    NavDestination() {
      Column() {
        OnThisDayGameToolbar({
          showDate: onThisDayGameChrome.showDate,
          dateText: onThisDayGameChrome.dateText,
          gameEnded: onThisDayGameChrome.gameEnded,
          onClose: () => this.finishGame()
        })
        Blank().layoutWeight(1)
      }.width('100%').height('100%').backgroundColor(wikiTheme.progressive)
    }
    .hideTitleBar(true)
    .backgroundColor(wikiTheme.progressive)
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
      const params = ctx.pathInfo.param as OnThisDayGameArgs | undefined
      const status = params?.gameStatus ?? -1
      if (!params?.wikiSite || !params.invokeSource) {
        throw new Error('OnThisDayGamePage requires wikiSite and invokeSource')
      }
      onThisDayGameChrome.initialize(status, params.invokeSource,
        this.getUIContext().getHostContext() as common.UIAbilityContext)
      const destination = status === 1 ? 'OnThisDayGameResultPage' : 'OnThisDayGameMainMenuPage'
      // Android replaces the activity FragmentContainer with the selected initial fragment.
      this.pathStack.replacePathByName(destination, params ?? undefined)
    })
  }
}
