import { wikiTheme } from './WikiTheme'
import { ToggleListScreen, ToggleSettingItem } from './components/ToggleListScreen/ToggleListScreen'
import { WikipediaAlertDialog } from './components/WikipediaAlertDialog/WikipediaAlertDialog'
import { CommunityModulePageViewModel } from './viewmodel/CommunityModulePageViewModel'
import { CommunityModuleSetting } from './model/CommunityModulePage/CommunityModuleSetting'
import { common } from '@kit.AbilityKit'

@Builder
export function CommunityModulePageBuilder() {
  CommunityModulePage()
}

@ComponentV2
export struct CommunityModulePage {
  @Local private vm: CommunityModulePageViewModel = new CommunityModulePageViewModel()
  private pathStack: NavPathStack = new NavPathStack()

  aboutToAppear(): void {
    this.vm.load(this.getUIContext().getHostContext() as common.UIAbilityContext)
  }

  private stringValue(resource: Resource): string {
    return this.getUIContext().getHostContext()!.resourceManager.getStringSync(resource.id)
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        ToggleListScreen({ title: $r('app.string.explore_feed_community_tab_label'),
          description: $r('app.string.home_feed_settings_community_modules_description'),
          modules: this.vm.modules.map((module: CommunityModuleSetting): ToggleSettingItem => ({ title: module.title,
            subtitle: this.stringValue(module.subtitle), key: module.key })), hiddenModules: this.vm.hiddenKeys,
          onToggle: (key: string, visible: boolean) => this.vm.toggle(key, visible),
          onBack: () => this.pathStack.pop() })
        if (this.vm.showAllOffDialog) {
          Column() {}.width('100%').height('100%').backgroundColor($r('app.color.black'))
            .opacity(0.32).onClick(() => this.vm.confirmAllOff())
          WikipediaAlertDialog({
            title: $r('app.string.home_feed_settings_community_empty_dialog_title'),
            message: $r('app.string.home_feed_settings_empty_dialog_text'),
            confirmButtonText: $r('app.string.home_feed_settings_empty_dialog_positive'),
            dismissButtonText: $r('app.string.custom_date_picker_dialog_cancel_button_text'),
            onDismissRequest: () => this.vm.confirmAllOff(),
            onConfirmButtonClick: () => this.vm.confirmAllOff(),
            onDismissButtonClick: () => this.vm.cancelAllOff()
          }).align(Alignment.Center).margin({ left: 24, right: 24 })
        }
      }.width('100%').height('100%')
    }
    .hideTitleBar(true).backgroundColor(wikiTheme.paper)
    .onReady((ctx: NavDestinationContext) => { this.pathStack = ctx.pathStack })
  }
}
