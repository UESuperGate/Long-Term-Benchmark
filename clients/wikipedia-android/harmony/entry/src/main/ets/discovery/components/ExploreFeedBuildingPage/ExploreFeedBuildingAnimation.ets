import lottie, { AnimationItem } from '@ohos/lottie'
import { exploreFeedBuildingAnimationData } from './AnimationData'

@ComponentV2
export struct ExploreFeedBuildingAnimation {
  private settings: RenderingContextSettings = new RenderingContextSettings(true)
  private ctx: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.settings)
  private item: AnimationItem | null = null
  private readonly animName: string = 'ExploreFeedBuildingPage_animation'

  private release(): void {
    lottie.destroy(this.animName)
    this.item = null
  }

  aboutToDisappear(): void {
    this.release()
  }

  build() {
    Canvas(this.ctx).width('100%').height(185)
      .onReady(() => {
        this.item = lottie.loadAnimation({
          container: this.ctx,
          renderer: 'canvas',
          loop: true,
          autoplay: true,
          animationData: exploreFeedBuildingAnimationData,
          name: this.animName
        })
      })
      .onDisAppear(() => this.release())
  }
}
