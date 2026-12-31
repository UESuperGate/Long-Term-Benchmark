// AppThemeM3.kt — M3 surface wrapper for editor/post overlays (minimal WP app palette).
@ComponentV2
export struct AppThemeM3 {
  @BuilderParam content: () => void = this.defaultContent;

  @Builder
  defaultContent(): void {
  }

  build() {
    Column() {
      this.content()
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.bottom_bar_notification_badge'))
  }
}