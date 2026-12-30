@ComponentV2
export struct FadeInAsyncImage {
  @Param model: ResourceStr = ''
  @Param contentDescription: ResourceStr = ''
  @Param contentScale: ImageFit = ImageFit.Contain
  @Param placeholder: Resource | undefined = undefined
  @Param error: Resource | undefined = undefined
  @Param fadeDurationMillis: number = 500
  @Param loadTimeThresholdMillis: number = 250
  @Local alpha: number = 0
  @Local failed: boolean = false

  private started: number = Date.now()

  @Monitor('model')
  restart(): void {
    this.started = Date.now()
    this.alpha = 0
    this.failed = false
  }

  build() {
    Image(this.model).width('100%').height('100%')
      .accessibilityText(this.contentDescription as string).accessibilityDescription(this.contentDescription as string).objectFit(this.contentScale)
      .alt(this.failed ? this.error : this.placeholder).opacity(this.alpha)
      .onComplete(() => {
        const duration = Date.now() - this.started > this.loadTimeThresholdMillis ? this.fadeDurationMillis : 0
        this.getUIContext().animateTo({ duration: duration }, () => { this.alpha = 1 })
      }).onError(() => {
        this.failed = true
        this.alpha = 1
      })
  }
}
