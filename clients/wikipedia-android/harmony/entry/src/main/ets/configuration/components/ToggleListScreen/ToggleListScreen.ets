import { wikiTheme } from '../../WikiTheme'
import { SettingsRow } from '../SettingsRow/SettingsRow'
import { WikiTopAppBar } from '../WikiTopAppBar/WikiTopAppBar'

@ComponentV2
export struct ToggleListScreen {
  @Param title: ResourceStr = ''
  @Param description: ResourceStr = ''
  @Param modules: ToggleSettingItem[] = []
  @Param hiddenModules: string[] = []
  @Event onToggle: (key: string, isVisible: boolean) => void = () => {}
  @Event onSubtitleLinkClick?: (url: string) => void
  @Event onBack: () => void = () => {}

  @Builder
  private moduleToggle(item: ToggleSettingItem) {
    Toggle({ type: ToggleType.Switch, isOn: !this.hiddenModules.includes(item.key) })
      .selectedColor(wikiTheme.progressive)
      .onChange((value: boolean) => this.onToggle(item.key, value))
  }

  build() {
    Column() {
      WikiTopAppBar({ title: this.title, onNavigationClick: this.onBack })
      Scroll() {
        Column({ space: 16 }) {
          Text(this.description).fontSize(14).fontColor(wikiTheme.primary).width('100%')
            .padding({ left: 16, right: 16, top: 8, bottom: 8 })
          // FOREACH-KEY: Module titles and subtitles are fixed settings labels; hidden state changes in the key.
          ForEach(this.modules, (item: ToggleSettingItem) => {
            SettingsRow({ title: item.title, subtitle: item.subtitle, onSubtitleLinkClick: this.onSubtitleLinkClick,
              trailingContent: () => { this.moduleToggle(item) } })
          }, (item: ToggleSettingItem) => item.key + this.hiddenModules.includes(item.key).toString())
        }.width('100%').alignItems(HorizontalAlign.Start)
      }.width('100%').layoutWeight(1).align(Alignment.TopStart)
    }.width('100%').height('100%').alignItems(HorizontalAlign.Start).backgroundColor(wikiTheme.paper)
  }
}

export interface ToggleSettingItem {
  title: ResourceStr
  subtitle: string
  key: string
}
