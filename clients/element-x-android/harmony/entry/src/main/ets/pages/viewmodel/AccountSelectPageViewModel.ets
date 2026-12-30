import { AccountSelectAccount, AccountSelectPageParams } from '../model/AccountSelectPage/AccountSelectAccount'
import { mainPageViewModel } from './MainPageViewModel'

@ObservedV2
export class AccountSelectPageViewModel {
  @Trace accounts: AccountSelectAccount[] = []
  @Trace currentSessionId: string = ''
  shareIntentData?: Object
  permalinkData?: Object

  load(params?: AccountSelectPageParams): void {
    this.currentSessionId = params?.currentSessionId ?? ''
    this.shareIntentData = params?.shareIntentData
    this.permalinkData = params?.permalinkData
    // Capture the list once on entry, matching the Android presenter snapshot.
    this.accounts = params?.accounts ?? mainPageViewModel.sessions.map((session): AccountSelectAccount => ({ userId: session.sessionId }))
  }
}
