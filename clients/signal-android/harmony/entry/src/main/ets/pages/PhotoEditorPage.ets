import { PhotoEditorPageViewModel, PhotoEditorTool } from './viewmodel/PhotoEditorPageViewModel'

@Builder
export function PhotoEditorPageBuilder() {
  PhotoEditorPage()
}

@ComponentV2
export struct PhotoEditorPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local private model: PhotoEditorPageViewModel = new PhotoEditorPageViewModel()

  build() {
    NavDestination() {
      Column() {
        Row() {
          Text($r('app.string.ImageEditorHud__cancel'))
            .fontColor($r('app.color.core_white'))
            .onClick(() => {
              this.pathStack.pop()
            })
          Blank().layoutWeight(1)
          if (this.model.canUndo) {
            Text($r('app.string.ImageEditorHud__undo'))
              .fontColor($r('app.color.core_white'))
              .margin({ right: 16 })
              .onClick(() => {
                this.model.canUndo = false
              })
          }
          Text($r('app.string.ImageEditorHud__done_editing'))
            .fontColor($r('app.color.signal_colorPrimary'))
            .onClick(() => {
              // TODO(data-layer): Persist edited image and return result to PhotoEditorActivity.
              this.pathStack.pop({ edited: true })
            })
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 12, bottom: 12 })
        .alignItems(VerticalAlign.Center)

        Column() {
          Image($r('app.media.symbol_photo_24'))
            .width(160)
            .height(160)
            .fillColor($r('app.color.core_grey_60'))
        }
        .layoutWeight(1)
        .width('100%')
        .justifyContent(FlexAlign.Center)

        Row() {
          this.toolLabel($r('app.string.ImageEditorHud__draw'), PhotoEditorTool.DRAW)
          this.toolLabel($r('app.string.ImageEditorHud__write_text'), PhotoEditorTool.TEXT)
          this.toolLabel($r('app.string.ImageEditorHud__blur'), PhotoEditorTool.BLUR)
          this.toolLabel($r('app.string.ImageEditorHud__add_a_sticker'), PhotoEditorTool.STICKER)
        }
        .width('100%')
        .justifyContent(FlexAlign.SpaceAround)
        .padding({ top: 8, bottom: 8 })
        .backgroundColor($r('app.color.signal_dark_colorSurface'))
      }
      .width('100%')
      .height('100%')
      .alignItems(HorizontalAlign.Start)
      .backgroundColor($r('app.color.signal_dark_colorSurface1'))
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.signal_dark_colorSurface1'))
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
    })
  }

  @Builder
  toolLabel(label: Resource, tool: PhotoEditorTool) {
  // BUILDER-STATIC: ImageEditorHud string resources are fixed at compile time.
    Text(label)
      .fontSize(12)
      .fontColor(this.model.activeTool === tool ?
        $r('app.color.signal_colorPrimary') :
        $r('app.color.core_white'))
      .padding({ left: 8, right: 8, top: 6, bottom: 6 })
      .onClick(() => {
        this.model.activeTool = tool
        if (tool === PhotoEditorTool.DRAW) {
          this.model.canUndo = true
        }
      })
  }
}