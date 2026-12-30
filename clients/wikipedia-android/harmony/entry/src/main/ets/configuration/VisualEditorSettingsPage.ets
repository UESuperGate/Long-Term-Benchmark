import { wikiTheme } from './WikiTheme'
import { WikiTopAppBar } from './components/WikiTopAppBar/WikiTopAppBar'
import { VisualEditorSettingsPageViewModel } from './viewmodel/VisualEditorSettingsPageViewModel'
import { common } from '@kit.AbilityKit'

interface VisualEditorSettingsParams {
  initialChoice?: number
}

@Builder
export function VisualEditorSettingsPageBuilder() {
  VisualEditorSettingsPage()
}

@ComponentV2
export struct VisualEditorSettingsPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: VisualEditorSettingsPageViewModel = new VisualEditorSettingsPageViewModel()

  @Builder
  private editorOption(choice: number, title: ResourceStr, subtitle: ResourceStr) {
    Row() {
      Column() {
        Text(title).fontSize(16).fontColor(wikiTheme.primary)
        Text(subtitle).fontSize(14).fontColor(wikiTheme.secondary)
      }.layoutWeight(1).alignItems(HorizontalAlign.Start)
      Radio({ value: String(choice), group: 'editorModeChoice' })
        .checked(this.vm.selectedChoice === choice)
        .hitTestBehavior(HitTestMode.None)
        .margin({ left: 16 })
    }.width('100%').constraintSize({ minHeight: 88 })
      .padding({ left: 16, right: 16, top: 12, bottom: 12 })
      .onClick(() => this.vm.choose(choice))
  }

  build() {
    NavDestination() {
      Column() {
        WikiTopAppBar({
          title: $r('app.string.editor_select_title_settings_screen'),
          onNavigationClick: () => this.pathStack.pop()
        })
        Scroll() {
          Column() {
            this.editorOption(0, $r('app.string.editor_select_dialog_ve_title'),
              $r('app.string.editor_select_dialog_ve_subtitle'))
            Divider().color(wikiTheme.border).strokeWidth(1).margin({ left: 16, right: 16 })
            this.editorOption(1, $r('app.string.editor_select_dialog_source_title'),
              $r('app.string.editor_select_dialog_source_subtitle'))
          }.width('100%').padding({ top: 4, bottom: 4 }).alignItems(HorizontalAlign.Start)
        }.width('100%').layoutWeight(1).align(Alignment.TopStart)
      }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
    }.hideTitleBar(true).backgroundColor(wikiTheme.paper)
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack
        this.vm.load(this.getUIContext().getHostContext() as common.UIAbilityContext)
      })
  }
}
