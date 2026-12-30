import { WikiTopAppBar } from './components/WikiTopAppBar/WikiTopAppBar'
import { wikiTheme } from './WikiTheme'
import { withAlphaOf } from './ThemeColor'
import { LicensePageViewModel } from './viewmodel/LicensePageViewModel'

interface LicenseParams {
  asset: string
}

@Builder
export function LicensePageBuilder() {
  LicensePage()
}

@ComponentV2
export struct LicensePage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local model: LicensePageViewModel = new LicensePageViewModel()

  build() {
    NavDestination() {
      Column() {
        WikiTopAppBar({
          title: $r('app.string.license_title', this.model.name),
          onNavigationClick: () => { this.pathStack.pop() }
        })
        Scroll() {
          Text(this.model.body)
            .copyOption(CopyOptions.LocalDevice)
            .fontSize(16)
            .lineHeight(24)
            .fontColor(withAlphaOf(wikiTheme.primary, 0.6))
            .width('100%')
            .padding({ left: 16, right: 16, top: 8, bottom: 8 })
        }
        .scrollBar(BarState.Off)
        .align(Alignment.TopStart)
        .layoutWeight(1)
        .width('100%')
      }
      .alignItems(HorizontalAlign.Start)
      .width('100%')
      .height('100%')
    }
    .hideTitleBar(true)
    .backgroundColor(wikiTheme.paper)
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
      const params = ctx.pathInfo.param as LicenseParams
      const host = this.getUIContext().getHostContext()
      if (host) {
        this.model.load(params?.asset ?? '', host.resourceManager)
      }
    })
  }
}
