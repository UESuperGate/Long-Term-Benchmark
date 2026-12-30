import { FOR_YOU_MODULES, ForYouModuleSetting } from '../model/ForYouModulePage/ForYouModuleSetting'
import { ModuleVisibilityStore } from '../model/ModuleVisibilityStore'
import { common } from '@kit.AbilityKit'

@ObservedV2
export class ForYouModulePageViewModel {
  @Trace hiddenKeys: string[] = []
  @Trace showReadAloudModule: boolean = false
  @Trace showAllOffDialog: boolean = false
  @Trace lastToggledOffKey: string = ''
  private context?: common.UIAbilityContext

  load(context: common.UIAbilityContext): void {
    this.context = context
    this.hiddenKeys = ModuleVisibilityStore.read(context)
  }

  modules(): ForYouModuleSetting[] {
    // TODO(data-layer): ReadAloudLeadSectionABTest controls the first module.
    return this.showReadAloudModule ? FOR_YOU_MODULES : FOR_YOU_MODULES.slice(1)
  }

  isVisible(key: string): boolean {
    return !this.hiddenKeys.includes(key)
  }

  toggle(key: string, visible: boolean): void {
    this.hiddenKeys = visible ? this.hiddenKeys.filter(item => item !== key) :
      [...this.hiddenKeys.filter(item => item !== key), key]
    if (this.context) ModuleVisibilityStore.write(this.context, this.hiddenKeys)
    if (!visible && this.modules().every(item => this.hiddenKeys.includes(item.key))) {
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
