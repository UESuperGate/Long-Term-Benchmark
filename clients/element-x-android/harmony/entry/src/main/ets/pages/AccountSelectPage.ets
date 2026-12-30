import { ElementBackButton } from '../components/BackButton/BackButton'
import { ElementMatrixUserRow } from '../components/MatrixUserRow/MatrixUserRow'
import { ElementTopAppBar } from '../components/TopAppBar/TopAppBar'
import { elementTheme } from '../components/ElementTheme'
import { AccountSelectAccount, AccountSelectPageParams } from './model/AccountSelectPage/AccountSelectAccount'
import { AccountSelectPageViewModel } from './viewmodel/AccountSelectPageViewModel'
import { mainPageViewModel } from './viewmodel/MainPageViewModel'

@Builder
export function AccountSelectPageBuilder() { AccountSelectPage() }

@ComponentV2
export struct AccountSelectPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: AccountSelectPageViewModel = new AccountSelectPageViewModel()

  private str(id: Resource): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(id.id) ?? ''
  }

  private selectAccount(account: AccountSelectAccount): void {
    const session = mainPageViewModel.sessions.find((item) => item.sessionId === account.userId)
    if (!session) {
      console.error(`Account selection failed: session ${account.userId} is no longer available`)
      return
    }
    mainPageViewModel.accountSelected(session)
  }

  @Builder
  private backButton() { ElementBackButton({ uiOnClick: () => this.pathStack.pop() }) }

  @Builder
  private accountRow(account: AccountSelectAccount) {
    Column() {
      ElementMatrixUserRow({ matrixUser: account })
        .padding({ left: 16, right: 16, top: 20, bottom: 20 })
      Divider().width('100%')
    }.width('100%').onClick(() => this.selectAccount(account))
  }

  build() {
    NavDestination() {
      Column() {
        ElementTopAppBar({ titleStr: this.str($r('app.string.common_select_account')),
          navigationIcon: () => { this.backButton() } })
        List() {
          ForEach(this.vm.accounts, (account: AccountSelectAccount) => {
            ListItem() { this.accountRow(account) }
          }, (account: AccountSelectAccount) => account.userId + ':' + (account.displayName ?? ''))
        }.width('100%').layoutWeight(1)
      }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
    }.hideTitleBar(true).backgroundColor(elementTheme.canvas())
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack
        this.vm.load(ctx.pathInfo.param as AccountSelectPageParams)
      })
  }
}
