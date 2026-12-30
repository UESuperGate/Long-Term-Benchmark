import { tintFilter } from '../../IconTint'

@ComponentV2
export struct SwipeAction {
  @Param swipeColor: ResourceColor = $r('app.color.red700')
  @Param swipeIcon: Resource = $r('app.media.ic_delete_white_24dp')
  @Param swipeIconTint: ResourceColor = Color.White
  @Param swipeIconAndTextFromTag: boolean = false
  @Param text: ResourceStr = ''
  @Event onSwipe?: () => void

  build() {
    Column({ space: 4 }) {
      Image(this.swipeIcon).width(24).height(24).supportSvg2(true).colorFilter(tintFilter(this.swipeIconTint))
      if (this.swipeIconAndTextFromTag) {
        Text(this.text).fontSize(12).fontColor(this.swipeIconTint)
      }
    }.width(80).height('100%').justifyContent(FlexAlign.Center).backgroundColor(this.swipeColor)
    .onClick(this.onSwipe)
  }
}
