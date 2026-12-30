import { UserInformationData } from '../model/UserInformationDialog/UserInformationData'

@ObservedV2
export class UserInformationDialogViewModel {
  @Trace info: UserInformationData = { username: '', editCount: 0, registrationDate: '' }

  initialize(info: UserInformationData): void {
    this.info = info
  }

  joinedText(ui: UIContext): string {
    const date = new Date(this.info.registrationDate)
    const formatted = isNaN(date.getTime()) ? '' :
      date.toLocaleDateString(undefined, { year: 'numeric', month: 'short', day: 'numeric' })
    return ui.getHostContext()!.resourceManager.getStringSync(
      $r('app.string.patroller_tasks_edits_list_user_information_dialog_joined_date_text').id, formatted)
  }

  editCountText(ui: UIContext): string {
    return ui.getHostContext()!.resourceManager.getStringSync(
      $r('app.string.patroller_tasks_edits_list_user_information_dialog_edit_count_text').id,
      this.info.editCount.toLocaleString())
  }
}
