import { common } from '@kit.AbilityKit'
import { SettingsStore } from '../model/SettingsStore'

@ObservedV2
export class VisualEditorSettingsPageViewModel {
  @Trace selectedChoice: number = 0
  private context?: common.UIAbilityContext

  load(context: common.UIAbilityContext): void {
    this.context = context
    this.selectedChoice = SettingsStore.readNumber(context, 'editorModeChoice', 0)
  }

  choose(choice: number): void {
    if (this.selectedChoice === choice) return
    this.selectedChoice = choice
    if (this.context) SettingsStore.write(this.context, 'editorModeChoice', choice)
  }
}
