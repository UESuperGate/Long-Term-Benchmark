import { CameraXPage } from './CameraXPage'
import { ImageEditorPage } from './ImageEditorPage'
import { MediaGalleryPage } from './MediaGalleryPage'

@ObservedV2
export class AvatarSelectionShellSelection {
  @Trace child: string = 'CameraXPage'
}

export const avatarSelectionShellSelection: AvatarSelectionShellSelection = new AvatarSelectionShellSelection()

interface AvatarSelectionShellParams {
  selected?: string
}

export function selectAvatarSelectionChild(name: string): void {
  if (name === 'CameraXPage' || name === 'ImageEditorPage' || name === 'MediaGalleryPage') {
    avatarSelectionShellSelection.child = name
  }
}

@Builder
export function AvatarSelectionShellBuilder() {
  AvatarSelectionShell()
}

@ComponentV2
export struct AvatarSelectionShell {
  @Local selection: AvatarSelectionShellSelection = avatarSelectionShellSelection

  build() {
    NavDestination() {
      if (this.selection.child === 'MediaGalleryPage') {
        MediaGalleryPage({ onNavigate: (name: string) => selectAvatarSelectionChild(name) })
      } else if (this.selection.child === 'ImageEditorPage') {
        ImageEditorPage({ onNavigate: (name: string) => selectAvatarSelectionChild(name) })
      } else {
        CameraXPage({ onNavigate: (name: string) => selectAvatarSelectionChild(name) })
      }
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.signal_dark_colorSurface1'))
    .onReady((ctx: NavDestinationContext) => {
      const params = ctx.pathInfo.param as AvatarSelectionShellParams | undefined
      selectAvatarSelectionChild(params?.selected ?? 'CameraXPage')
    })
  }
}
