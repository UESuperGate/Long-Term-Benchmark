import { tintFilter } from '../IconTint'

@ObservedV2
export class HomeTabs {
  @Trace selected: number = 0

  select(index: number): void {
    this.selected = index === 1 ? 1 : 0
  }

  back(): boolean {
    if (this.selected === 0) return false
    this.select(0)
    return true
  }
}

// HomeView.kt
@ComponentV2
export struct ElementHomeShell {
  @Require @Param tabs: HomeTabs
  @BuilderParam chats: () => void
  @BuilderParam spaces: () => void
  @Event onReselect: (index: number) => void = () => {}
  @Event onCreate: (index: number) => void = () => {}
  @Builder
  tab(index: number, icon: Resource, active: Resource, label: Resource) {
    Image(this.tabs.selected === index ? active : icon).width(56).height(40)
      .padding({ left: 16, right: 16, top: 8, bottom: 8 }).borderRadius(20)
      .backgroundColor(this.tabs.selected === index ? $r('app.color.compound_bg_canvas_default') : Color.Transparent)
      .supportSvg2(true).colorFilter(tintFilter(this.tabs.selected === index ? $r('app.color.compound_icon_primary') : $r('app.color.compound_icon_secondary')))
      .accessibilityText(label).accessibilityDescription(label)
      .onClick(() => {
        if (this.tabs.selected === index) {
          this.onReselect(index)
        } else {
          this.tabs.select(index)
        }
      })
  }

  build() {
    Stack({ alignContent: Alignment.Bottom }) {
      if (this.tabs.selected === 0) {
        this.chats()
      } else {
        this.spaces()
      }
      Row({ space: 12 }) {
        Row({ space: 16 }) {
          this.tab(0, $r('app.media.ic_compound_chat'), $r('app.media.ic_compound_chat_solid'), $r('app.string.screen_home_tab_chats'))
          this.tab(1, $r('app.media.ic_compound_space'), $r('app.media.ic_compound_space_solid'), $r('app.string.screen_home_tab_spaces'))
        }.padding({ left: 12, right: 12, top: 8, bottom: 8 }).borderRadius(32)
        .backgroundColor($r('app.color.compound_bg_subtle_secondary')).shadow({ radius: 8, color: $r('app.color.home_toolbar_shadow') })
        Image($r('app.media.ic_compound_plus')).width(56).height(56).padding(16).borderRadius(28)
          .supportSvg2(true).colorFilter(tintFilter($r('app.color.compound_icon_on_solid_primary')))
          .backgroundColor($r('app.color.compound_bg_accent_rest'))
          .accessibilityText(this.tabs.selected === 0 ? $r('app.string.action_create_room') : $r('app.string.action_create_space')).accessibilityDescription(this.tabs.selected === 0 ? $r('app.string.action_create_room') : $r('app.string.action_create_space'))
          .onClick(() => this.onCreate(this.tabs.selected))
      }.margin({ bottom: 16 })
    }.width('100%').height('100%')
  }
}
