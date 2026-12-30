@ObservedV2
export class SemanticSearchFeedbackDialogViewModel {
  @Trace selectedRating: boolean | undefined = undefined

  selectRating(rating: boolean): void {
    this.selectedRating = rating
  }
}
