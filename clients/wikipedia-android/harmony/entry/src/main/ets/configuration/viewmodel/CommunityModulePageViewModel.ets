import { COMMUNITY_MODULES, CommunityModuleSetting } from '../model/CommunityModulePage/CommunityModuleSetting'
import { ModuleVisibilityStore } from '../model/ModuleVisibilityStore'
import { common } from '@kit.AbilityKit'

@ObservedV2
export class CommunityModulePageViewModel {
  @Trace hiddenKeys: string[] = []
  @Trace showAllOffDialog: boolean = false
  @Trace lastToggledOffKey: string = ''
  readonly modules: CommunityModuleSetting[] = COMMUNITY_MODULES
  private context?: common.UIAbilityContext

  load(context: common.UIAbilityContext): void {
    this.context = context
    this.hiddenKeys = ModuleVisibilityStore.read(context)
  }

  isVisible(key: string): boolean {
    return !this.hiddenKeys.includes(key)
  }

  toggle(key: string, visible: boolean): void {
    this.hiddenKeys = visible ? this.hiddenKeys.filter(item => item !== key) :
      [...this.hiddenKeys.filter(item => item !== key), key]
    if (this.context) ModuleVisibilityStore.write(this.context, this.hiddenKeys)
    if (!visible && this.modules.every(item => this.hiddenKeys.includes(item.key))) {
      this.lastToggledOffKey = key
      this.showAllOffDialog = true
    }
  }

  confirmAllOff(): void {
    this.showAllOffDialog = false
  }

  cancelAllOff(): void {
    this.showAllOffDialog = false
    this.toggle(this.lastToggledOffKey, true)
  }
}
