import { AppSettingsPage } from './AppSettingsPage'
import { HelpPage } from './HelpPage'
import { InvitePage } from './InvitePage'
import { LinkDevicePage } from './LinkDevicePage'

@ObservedV2
export class AppSettingsShellSelection {
  @Trace child: string = 'AppSettingsPage'
}

export const appSettingsShellSelection: AppSettingsShellSelection = new AppSettingsShellSelection()

interface AppSettingsShellParams {
  selected?: string
}

export function selectAppSettingsChild(name: string): void {
  if (name === 'AppSettingsPage' || name === 'HelpPage' || name === 'InvitePage' || name === 'LinkDevicePage') {
    appSettingsShellSelection.child = name
  }
}

@Builder
export function AppSettingsShellBuilder() {
  AppSettingsShell()
}

@ComponentV2
export struct AppSettingsShell {
  @Local selection: AppSettingsShellSelection = appSettingsShellSelection

  build() {
    NavDestination() {
      if (this.selection.child === 'HelpPage') {
        HelpPage({ onNavigate: (name: string) => selectAppSettingsChild(name) })
      } else if (this.selection.child === 'InvitePage') {
        InvitePage({ onNavigate: (name: string) => selectAppSettingsChild(name) })
      } else if (this.selection.child === 'LinkDevicePage') {
        LinkDevicePage({ onNavigate: (name: string) => selectAppSettingsChild(name) })
      } else {
        AppSettingsPage({ onNavigate: (name: string) => selectAppSettingsChild(name) })
      }
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.signal_colorSurface1'))
    .onReady((ctx: NavDestinationContext) => {
      const params = ctx.pathInfo.param as AppSettingsShellParams | undefined
      selectAppSettingsChild(params?.selected ?? 'AppSettingsPage')
    })
  }
}
