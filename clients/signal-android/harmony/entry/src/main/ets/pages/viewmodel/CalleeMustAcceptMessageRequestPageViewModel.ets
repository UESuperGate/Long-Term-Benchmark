// CalleeMustAcceptMessageRequestViewModel.java:11-21 observes the recipient.
// TODO(data-layer) Resolve recipientId through the migrated recipient repository.
@ObservedV2
export class CalleeMustAcceptMessageRequestPageViewModel {
  @Trace recipientId: string = ''
  @Trace recipientName: string = ''

  setRecipient(recipientId: string, recipientName: string): void {
    this.recipientId = recipientId
    this.recipientName = recipientName
  }
}
