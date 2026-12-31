@ObservedV2
export class ChatWallpaperPreviewPageViewModel {
  // TODO(data-layer): Load wallpaper repository and selected index.
  @Trace wallpaperIndex: number = 0
  @Trace wallpaperCount: number = 3
  @Trace canApply: boolean = true

  wallpaperColor(index: number): Resource {
    const colors: Resource[] = [
      $r('app.color.signal_colorSurface'),
      $r('app.color.core_grey_90'),
      $r('app.color.signal_colorPrimary')
    ]
    return colors[index % colors.length]
  }
}