@ObservedV2
export class ExploreFeedBuildingPageViewModel {
  @Trace finished: boolean = false
  private timer: number = 0

  start(onFinished: () => void): void {
    this.stop()
    this.finished = false
    this.timer = setTimeout(() => {
      if (this.finished) return
      this.finished = true
      onFinished()
    }, 2000)
  }

  stop(): void {
    if (this.timer !== 0) clearTimeout(this.timer)
    this.timer = 0
  }
}
