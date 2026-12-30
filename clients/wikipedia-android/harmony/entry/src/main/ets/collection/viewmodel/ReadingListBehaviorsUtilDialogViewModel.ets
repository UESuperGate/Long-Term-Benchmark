
@ObservedV2
export class ReadingListBehaviorsUtilDialogViewModel {
  @Trace listTitle: string = ''

  initialize(title: string): void {
    this.listTitle = title
  }

  message(ui: UIContext): string {
    return ui.getHostContext()!.resourceManager.getStringSync(
      $r('app.string.reading_list_delete_confirm').id, this.listTitle)
  }
}
