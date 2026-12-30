// libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/utils/DelayedVisibility.kt
@ComponentV2
export struct ElementDelayedVisibility {
  @Param duration: number = 300
  @BuilderParam block: () => void
  @Local visible: boolean = false
  private timer: number = -1

  aboutToAppear(): void {
    this.timer = setTimeout(() => {
      this.getUIContext().animateTo({ duration: 200 }, () => { this.visible = true })
    }, this.duration)
  }

  aboutToDisappear(): void {
    clearTimeout(this.timer)
  }

  build() {
    Column() {
      if (this.visible) {
        Column() { this.block() }.transition(TransitionEffect.OPACITY)
      }
    }
  }
}
