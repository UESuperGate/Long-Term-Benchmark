import { MediaGalleryPage } from './MediaGalleryPage'

interface WallpaperImageSelectionParams {
  recipientId?: string
}

@Builder
export function WallpaperImageSelectionPageBuilder() {
  WallpaperImageSelectionPage()
}

@ComponentV2
export struct WallpaperImageSelectionPage {
  private pathStack: NavPathStack = new NavPathStack()
  private recipientId?: string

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
      const params = context.pathInfo.param as WallpaperImageSelectionParams | undefined
      this.recipientId = params?.recipientId
    })
  }
}
