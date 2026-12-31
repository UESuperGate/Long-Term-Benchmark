import { BlockedUsersRepository } from '../../contacts/BlockedUsersRepository'
import { BlockedRecipient } from '../model/BlockedUsersPage2/BlockedRecipient'

@ObservedV2
export class BlockedUsersPageViewModel {
  @Trace selecting: boolean = false
  @Trace query: string = ''
  @Trace blocked: BlockedRecipient[] = []
  @Trace searchResults: BlockedRecipient[] = []

  async onAppear(): Promise<void> {
    this.blocked = await BlockedUsersRepository.loadBlocked()
  }

  async onQueryChanged(value: string): Promise<void> {
    this.query = value
    this.searchResults = await BlockedUsersRepository.searchContacts(value)
  }

  openPicker(): void {
    this.selecting = true
    this.query = ''
    this.searchResults = []
  }

  closePicker(): void {
    this.selecting = false
    this.query = ''
    this.searchResults = []
  }

  async blockSelected(recipient: BlockedRecipient): Promise<void> {
    await BlockedUsersRepository.block(recipient.id)
    this.blocked = await BlockedUsersRepository.loadBlocked()
    this.closePicker()
  }
}