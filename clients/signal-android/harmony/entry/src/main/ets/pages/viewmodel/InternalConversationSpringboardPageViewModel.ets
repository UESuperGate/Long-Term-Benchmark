@ObservedV2
export class InternalConversationSpringboardPageViewModel {
  @Trace hasWallpaper: boolean = false

  setWallpaper(value: boolean): void {
    this.hasWallpaper = value
  }
}
