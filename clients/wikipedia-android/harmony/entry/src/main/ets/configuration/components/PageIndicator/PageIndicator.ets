import { wikiTheme } from '../../WikiTheme'

@ComponentV2
export struct PageIndicator {
  @Param pageCount: number = 0
  @Param currentPage: number = 0
  @Param animationDuration: number = 500
  @Param indicatorSpacing: number = 12
  @Param maxIndicatorSize: number = 8
  @Param activeColor: ResourceColor = wikiTheme.progressive
  @Param inactiveColor: ResourceColor = wikiTheme.inactive

  private diameter(index: number): number {
    const distance = Math.abs(index - this.currentPage)
    return this.maxIndicatorSize / (distance <= 4 ? 1 : distance === 5 ? 2 : 4)
  }

  build() {
    Row({ space: this.indicatorSpacing }) {
      ForEach(Array.from(new Array<number>(this.pageCount).keys()), (index: number) => {
        Stack() {
          Circle().width(this.diameter(index)).height(this.diameter(index))
            .fill(index === this.currentPage ? this.activeColor : this.inactiveColor)
            .animation({ duration: this.animationDuration, curve: Curve.FastOutSlowIn })
        }.width(this.maxIndicatorSize).height(this.maxIndicatorSize)
      }, (index: number) => index.toString())
    }
  }
}
