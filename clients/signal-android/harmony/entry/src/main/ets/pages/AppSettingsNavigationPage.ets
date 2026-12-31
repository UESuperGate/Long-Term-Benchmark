import { AppSettingsPage } from './AppSettingsPage'
import { selectAppSettingsChild } from './AppSettingsShell'

interface AppSettingsNavigationParams {
  startRoute?: string
}

@Builder
export function AppSettingsNavigationPageBuilder() {
  AppSettingsNavigationPage()
}

@ComponentV2
export struct AppSettingsNavigationPage {
  private pathStack: NavPathStack = new NavPathStack()

  private navigate(name: string): void {
    if (name === 'AppSettingsPage' || name === 'HelpPage' || name === 'InvitePage' || name === 'LinkDevicePage') {
      selectAppSettingsChild(name)
      this.pathStack.replacePathByName('AppSettingsShell', { selected: name })
    } else {
      this.pathStack.pushPathByName(name, null)
    }
  }

  build() {
    NavDestination() {
      AppSettingsPage({ onNavigate: (name: string) => this.navigate(name) })
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.signal_colorSurface1'))
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
      const params = ctx.pathInfo.param as AppSettingsNavigationParams | undefined
      if (params?.startRoute && params.startRoute.length > 0) {
        this.navigate(params.startRoute)
      }
    })
  }
}
