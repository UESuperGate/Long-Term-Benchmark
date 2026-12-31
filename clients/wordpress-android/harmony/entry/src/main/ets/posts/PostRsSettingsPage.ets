import { PostRsSettingsPageViewModel } from './viewmodel/PostRsSettingsPageViewModel'

@Builder
export function PostRsSettingsPageBuilder() {
  PostRsSettingsPage()
}

@ComponentV2
export struct PostRsSettingsPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local private vm: PostRsSettingsPageViewModel = new PostRsSettingsPageViewModel()

  @Builder
  private section(title: Resource) {
    Text(title).padding({ left: 16, right: 16, top: 24, bottom: 8 })
  }

  @Builder
  private settingsRow(title: Resource, onSelect: () => void) {
    Row() {
      Text(title).layoutWeight(1)
      Text($r('app.string.none'))
    }
    .width('100%').padding({ left: 16, right: 16, top: 14, bottom: 14 })
    .onClick(onSelect)
    Divider()
  }

  build() {
    NavDestination() {
      Scroll() {
        Column() {
          Text($r('app.string.post_rs_settings_featured_image_not_set'))
            .width('100%').padding(12)
            .onClick(() => this.pathStack.pushPathByName('MediaPickerPage', null))
          this.section($r('app.string.post_settings_publish'))
          this.settingsRow($r('app.string.post_settings_status'), () => {})
          this.settingsRow($r('app.string.post_settings_time_and_date'), () => {})
          this.settingsRow($r('app.string.password'), () => {})
          this.settingsRow($r('app.string.post_settings_author'), () => {})
          this.section($r('app.string.post_settings_categories_and_tags'))
          this.settingsRow($r('app.string.categories'), () => this.pathStack.pushPathByName('TermSelectionPage', null))
          this.settingsRow($r('app.string.post_settings_tags'), () => this.pathStack.pushPathByName('TermSelectionPage', null))
          this.section($r('app.string.post_settings_more_options'))
          Toggle({ type: ToggleType.Switch, isOn: this.vm.sticky })
            .onChange(() => this.vm.toggleSticky())
          this.settingsRow($r('app.string.post_settings_post_format'), () => {})
          this.settingsRow($r('app.string.post_settings_slug'), () => {})
          this.settingsRow($r('app.string.post_settings_excerpt'), () => {})
        }.alignItems(HorizontalAlign.Start).width('100%')
      }.align(Alignment.TopStart)
    }
    .hideTitleBar(true)
    .onReady((ctx: NavDestinationContext) => { this.pathStack = ctx.pathStack })
  }
}
