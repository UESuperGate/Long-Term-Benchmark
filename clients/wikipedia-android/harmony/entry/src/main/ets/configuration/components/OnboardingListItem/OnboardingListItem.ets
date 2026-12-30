import { wikiTheme } from '../../WikiTheme'
import { tintFilter } from '../../IconTint'

@ComponentV2
export struct OnboardingListItem {
  @Require @Param item: OnboardingItem

  build() {
    Row({ space: 12 }) {
      Image(this.item.icon).width(24).height(24).margin({ top: 2.5 }).supportSvg2(true).colorFilter(tintFilter(wikiTheme.progressive))
      Column({ space: 4 }) {
        Text(this.item.title).fontSize(16).fontWeight(FontWeight.Medium).fontColor(wikiTheme.primary)
        if (this.item.subtitleString || this.item.subTitle) {
          Text(this.item.subtitleString ?? this.item.subTitle).fontSize(14).fontColor(wikiTheme.secondary)
        }
      }.alignItems(HorizontalAlign.Start).layoutWeight(1)
    }.width('100%').alignItems(VerticalAlign.Top)
  }
}

export interface OnboardingItem {
  icon: Resource
  title: ResourceStr
  subTitle?: ResourceStr
  subtitleString?: string
}
