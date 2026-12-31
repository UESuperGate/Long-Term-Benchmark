import { SignalStore } from '../../preferences/SignalStore'

@ObservedV2
export class AppSettingsNavigationPageViewModel {
  @Trace pendingStartRoute: string = ''
  @Trace themeVersion: number = 0

  consumeStartRoute(): string {
    const route = this.pendingStartRoute
    this.pendingStartRoute = ''
    return route
  }

  setStartRoute(route: string | undefined): void {
    if (route !== undefined && route.length > 0) {
      this.pendingStartRoute = route
    }
  }

  onNewIntent(route: string): void {
    this.pendingStartRoute = route
    this.themeVersion += 1
  }

  onThemeChanged(): void {
    this.themeVersion = SignalStore.get().settings.theme
  }
}