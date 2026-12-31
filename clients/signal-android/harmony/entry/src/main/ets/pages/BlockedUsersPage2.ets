import { BlockedUserRow } from './components/BlockedUsersPage2/BlockedUserRow'
import { BlockUnblockDialog2 } from './components/BlockUnblockDialog2/BlockUnblockDialog2'
import { BlockedRecipient } from './model/BlockedUsersPage2/BlockedRecipient'
import { SingleContactSelectionNavParams } from './NavigationParams'
import { BlockedUsersPage2ViewModel } from './viewmodel/BlockedUsersPage2ViewModel'

@Builder
export function BlockedUsersPage2Builder() {
  BlockedUsersPage2Route()
}

@ComponentV2
struct BlockedUsersPage2Route {
  private pathStack: NavPathStack = new NavPathStack()

  build() {
    NavDestination() {
      BlockedUsersPage2({
        onAddBlockedUser: () => {
          const params: SingleContactSelectionNavParams = { blockedUserSelection: true }
          this.pathStack.pushPathByName('SingleContactSelectionPage', params)
        }
      })
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.signal_colorBackground'))
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
    })
  }
}

@ComponentV2
export struct BlockedUsersPage2 {
  @Param onAddBlockedUser: () => void = () => {}
  @Local model: BlockedUsersPage2ViewModel = new BlockedUsersPage2ViewModel()

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      Column() {
        Column() {
          Text($r('app.string.BlockedUsersActivity__add_blocked_user'))
            .fontSize(16)
            .fontColor($r('app.color.signal_colorOnSurface'))
            .padding({ top: 8 })
          Text($r('app.string.BlockedUsersActivity__blocked_users_will'))
            .fontSize(14)
            .fontColor($r('app.color.signal_text_secondary'))
            .lineHeight(20)
            .padding({ bottom: 8 })
        }
        .width('100%')
        .padding({ left: 16, right: 16 })
        .alignItems(HorizontalAlign.Start)
        .onClick(() => this.onAddBlockedUser())

        Text($r('app.string.BlockedUsersActivity__blocked_users'))
          .fontSize(16)
          .fontWeight(FontWeight.Bold)
          .width('100%')
          .constraintSize({ minHeight: 48 })
          .padding({ left: 16, right: 16, top: 16, bottom: 12 })

        if (this.model.isEmpty()) {
          Text($r('app.string.BlockedUsersActivity__no_blocked_users'))
            .fontSize(14)
            .fontColor($r('app.color.signal_colorOnSurface'))
            .margin({ top: 20 })
            .alignSelf(ItemAlign.Center)
        } else {
          List() {
            ForEach(this.model.recipients,
              (recipient: BlockedRecipient) => {
                ListItem() {
                  BlockedUserRow({
                    recipient: recipient,
                    onRowClick: (row) => this.model.onRecipientClicked(row)
                  })
                }
              },
              (item: BlockedRecipient) => `${item.id}|${item.displayName}|${item.username}|${item.blockedAtLabel}`)
          }
          .width('100%')
          .layoutWeight(1)
          .align(Alignment.TopStart)
        }
      }
      .width('100%')
      .height('100%')
      .alignItems(HorizontalAlign.Start)

      // OVERLAY: BlockUnblockDialog2
      BlockUnblockDialog2({
        visible: this.model.showUnblockDialog,
        onDismiss: () => {
          this.model.dismissUnblockDialog()
        },
        onConfirm: () => {
          this.model.confirmUnblock()
        }
      })
    }
    .width('100%')
    .height('100%')
  }
}