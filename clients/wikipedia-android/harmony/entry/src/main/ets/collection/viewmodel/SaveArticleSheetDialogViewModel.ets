import { SaveArticleUiModel, SaveCollectionUiModel } from '../model/SaveArticleSheetDialog/SaveArticleSheetModels'

@ObservedV2
export class SaveArticleSheetDialogViewModel {
  @Trace article: SaveArticleUiModel = { title: '', isSaved: false }
  @Trace collections: SaveCollectionUiModel[] = []

  initialize(article: SaveArticleUiModel, collections: SaveCollectionUiModel[]): void {
    this.article = article
    this.collections = collections
  }

  hasCustomMembership(): boolean {
    return this.collections.some((collection: SaveCollectionUiModel) => collection.containsArticle)
  }

  collectionSummary(ui: UIContext, count: number): string {
    const label = ui.getHostContext()!.resourceManager.getPluralStringValueSync(
      $r('app.plural.format_reading_list_statistical_summary_without_size').id, count)
    return label.replace(/%[0-9$]*d/g, count.toString())
  }
}
