import { wikiTheme } from '../../WikiTheme'
import { tintFilter } from '../../IconTint'

@ComponentV2
export struct SettingRow {
  @Require @Param title: Resource
  @Param summary: ResourceStr = ''
  @Param checked: boolean | undefined = undefined
  @Param external: boolean = false
  @Param beta: boolean = false
  @Event action: () => void = () => {}

  build() {
    Row({ space: 16 }) {
      Column() {
        Text(this.title).fontSize(16).fontColor(wikiTheme.primary).padding({ bottom: 4 })
        if (this.summary !== '') {
          Text(this.summary).fontSize(14).fontColor(wikiTheme.secondary)
        }
      }.layoutWeight(1).alignItems(HorizontalAlign.Start)
      if (this.checked !== undefined) {
        Toggle({ type: ToggleType.Switch, isOn: this.checked })
          .width(52).height(32).selectedColor(wikiTheme.progressive)
          .hitTestBehavior(HitTestMode.None).focusable(false)
      } else if (this.external) {
        Image($r('app.media.ic_open_in_new_black_24px')).supportSvg2(true)
          .colorFilter(tintFilter(wikiTheme.secondary)).width(24).height(24)
      }
    }.width('100%').constraintSize({ minHeight: 56 })
    .padding({ left: 16, right: 16, top: this.beta ? 4 : 16, bottom: 16 })
    .accessibilityGroup(true).onClick(this.action)
  }
}
