interface WallpaperCropParams {
  imageUri?: string
  recipientId?: string
}

@Builder
export function WallpaperCropPageBuilder() {
  WallpaperCropPage()
}

@ComponentV2
export struct WallpaperCropPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local private imageUri: string = ''
  @Local private blurred: boolean = false

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        if (this.imageUri.length > 0) {
          Image(this.imageUri).width('100%').height('100%').objectFit(ImageFit.Cover)
        }
        // Android centers the date, blur control and action in ConstraintLayout.
        Column() {
          Row() {
            Text('‹').fontSize(28).onClick(() => this.pathStack.pop())
            Text($r('app.string.ChatWallpaperPreviewActivity__preview')).margin({ left: 16 })
          }.width('100%').height(56).padding({ left: 16, right: 16 })
            .backgroundColor($r('app.color.wallpaper_preview_background'))
          Text($r('app.string.DateUtils_today')).margin({ top: 20 }).padding({ left: 10, right: 10, top: 4, bottom: 4 })
          Column() {
            Text($r('app.string.WallpaperCropActivity__pinch_to_zoom_drag_to_adjust'))
            Text($r('app.string.DateUtils_just_now'))
          }.alignItems(HorizontalAlign.Start).padding({ left: 12, right: 12, top: 7, bottom: 7 })
            .margin({ left: 16, right: 48, top: 20 }).alignSelf(ItemAlign.Start)
          Column() {
            Text($r('app.string.WallpaperCropActivity__set_wallpaper_for_all_chats'))
            Text($r('app.string.DateUtils_just_now')).alignSelf(ItemAlign.End)
          }.padding({ left: 12, right: 12, top: 7, bottom: 7 })
            .margin({ left: 48, right: 16, top: 12 }).alignSelf(ItemAlign.End)
          Blank()
          Row() {
            Text($r('app.string.WallpaperCropActivity__blur_photo'))
            Toggle({ type: ToggleType.Switch, isOn: this.blurred }).onChange((value: boolean) => {
              this.blurred = value
            })
          }.padding({ left: 14, right: 6, top: 6, bottom: 6 }).margin({ bottom: 17 })
          Row() {
            Button($r('app.string.ChatWallpaperPreviewActivity__set_wallpaper')).onClick(() => {
              // UNWIRED: WallpaperCropActivity.java:154 — render and persist the crop through the migrated wallpaper service.
            })
          }.justifyContent(FlexAlign.Center).width('100%').height(60)
            .backgroundColor($r('app.color.wallpaper_preview_background'))
        }.width('100%').height('100%').alignItems(HorizontalAlign.Center)
      }.width('100%').height('100%')
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.signal_colorBackground'))
    .onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack
      const params = context.pathInfo.param as WallpaperCropParams | undefined
      this.imageUri = params?.imageUri ?? ''
    })
  }
}
