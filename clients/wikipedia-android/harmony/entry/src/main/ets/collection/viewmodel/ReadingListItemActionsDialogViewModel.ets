import { ReadingListItemActionsData } from '../model/ReadingListItemActionsDialog/ReadingListItemActionsData'

@ObservedV2
export class ReadingListItemActionsDialogViewModel {
  @Trace data: ReadingListItemActionsData = {
    pageId: 0, displayTitle: '', readingListName: '', readingListSize: 0,
    customCollectionCount: 0, offline: false, hasActionMode: false
  }

  initialize(data: ReadingListItemActionsData): void {
    this.data = data
  }

  collectionLabel(ui: UIContext): ResourceStr {
    if (this.data.customCollectionCount === 0) {
      return $r('app.string.reading_list_add_to_collection')
    }
    const label = ui.getHostContext()!.resourceManager.getPluralStringValueSync(
      $r('app.plural.reading_list_in_collections').id, this.data.customCollectionCount)
    return label.replace('%d', this.data.customCollectionCount.toString())
  }

  removeLabel(ui: UIContext): ResourceStr {
    if (this.data.readingListSize === 1) {
      return ui.getHostContext()!.resourceManager.getStringSync($r('app.string.reading_list_remove_from_list').id,
        this.data.readingListName)
    }
    return $r('app.string.reading_list_remove_from_lists')
  }
}
