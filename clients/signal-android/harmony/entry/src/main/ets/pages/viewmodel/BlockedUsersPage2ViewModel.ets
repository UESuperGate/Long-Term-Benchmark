import { BlockedRecipient } from '../model/BlockedUsersPage2/BlockedRecipient'

@ObservedV2
export class BlockedUsersPage2ViewModel {
  @Trace recipients: BlockedRecipient[] = []
  @Trace showUnblockDialog: boolean = false
  @Trace pendingUnblock: BlockedRecipient | null = null

  isEmpty(): boolean {
    return this.recipients.length === 0
  }

  onRecipientClicked(recipient: BlockedRecipient): void {
    this.pendingUnblock = recipient
    this.showUnblockDialog = true
  }

  confirmUnblock(): void {
    if (this.pendingUnblock !== null) {
      const id = this.pendingUnblock.id
      this.recipients = this.recipients.filter((item) => item.id !== id)
    }
    this.dismissUnblockDialog()
    // TODO(data-layer): BlockedUsersViewModel.unblock(recipientId)
  }

  dismissUnblockDialog(): void {
    this.showUnblockDialog = false
    this.pendingUnblock = null
  }
}