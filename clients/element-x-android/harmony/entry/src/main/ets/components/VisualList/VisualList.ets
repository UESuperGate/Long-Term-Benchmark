import { tintFilter } from '../IconTint'
import { VisualListItemData } from './VisualListModels'
// Implementation: HomePage
// libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/components/visuallist/VisualList.kt
@ComponentV2
export struct ElementVisualList {
  @Param items?: VisualListItemData[] = undefined
  @Param uiBackgroundColor: ResourceColor = $r('app.color.compound_bg_subtle_secondary')
  @Param iconTint: ResourceColor = $r('app.color.compound_icon_secondary')
  @Param iconSize: number = 20
  @Param textStyle?: Font = undefined
  @Param textColor: ResourceColor = $r('app.color.compound_text_primary')
  @Param verticalArrangement?: Object = undefined

  build() {
    Column({ space: 4 }) {
      ForEach(this.items ?? [], (item: VisualListItemData) => {
        Row({ space: 12 }) {
          if (item.iconVector) { Image(item.iconVector).width(this.iconSize).height(this.iconSize).supportSvg2(true).colorFilter(tintFilter(this.iconTint)) }
          Text(item.message as ResourceStr).layoutWeight(1).font(this.textStyle ?? { size: 16 }).fontColor(this.textColor)
        }.width('100%').padding(16).borderRadius(8).backgroundColor(this.uiBackgroundColor)
      })
    }.width('100%')
  }
}
