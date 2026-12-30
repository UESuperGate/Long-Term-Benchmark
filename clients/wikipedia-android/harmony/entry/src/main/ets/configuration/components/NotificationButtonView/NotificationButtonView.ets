import { wikiTheme } from '../../WikiTheme'
import { tintFilter } from '../../IconTint'

@ComponentV2
export struct NotificationButtonView {
  @Param unreadCount: number = 0
  @Param icon: Resource = $r('app.media.ic_notifications_black_24dp')
  @Event action?: () => void

  build() {
    Stack({ alignContent: Alignment.TopEnd }) {
      Image(this.icon).width(24).height(24).supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary))
      if (this.unreadCount > 0) {
        Text(this.unreadCount.toString()).fontSize(10).fontColor($r('app.color.white'))
          .padding({ left: 4, right: 4 }).height(14).borderRadius(7).backgroundColor($r('app.color.red700'))
          .offset({ x: 6, y: -4 }).hitTestBehavior(HitTestMode.None)
      }
    }.padding(12).width(48).height(48).onClick(this.action)
  }
}
