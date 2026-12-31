import { MediaGalleryPage } from './MediaGalleryPage'

@Builder
export function QrImageSelectionPageBuilder() {
  QrImageSelectionPage()
}

@ComponentV2
export struct QrImageSelectionPage {
  private pathStack: NavPathStack = new NavPathStack()

  build() {
    NavDestination() {
      MediaGalleryPage({
        onNavigate: (name: string) => {
          if (name === 'back') {
            this.pathStack.pop()
          }
        }
      })
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.signal_dark_colorSurface1'))
    .onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack
    })
  }
}
