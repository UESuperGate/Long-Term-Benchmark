import { RouteArgs } from './model/RouteArgs'
import { ElementTopAppBar } from '../components/TopAppBar/TopAppBar'
import { ElementBackButton } from '../components/BackButton/BackButton'
import { ElementAvatar } from '../components/Avatar/Avatar'
import { ElementListItem } from '../components/ListItem/ListItem'
import { ElementConfirmationDialog } from '../components/ConfirmationDialog/ConfirmationDialog'
import { ElementRetryDialog } from '../components/RetryDialog/RetryDialog'
import { ElementProgressDialog } from '../components/ProgressDialog/ProgressDialog'
import { tintFilter } from '../components/IconTint'
import { elementTheme } from '../components/ElementTheme'
import { UserProfilePageViewModel } from './viewmodel/UserProfilePageViewModel'
import { UserProfilePageParams } from './model/UserProfilePage/UserProfileData'

@Builder
export function UserProfilePageBuilder() { UserProfilePage() }

@ComponentV2
export struct UserProfilePage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: UserProfilePageViewModel = new UserProfilePageViewModel()

  private str(id: Resource): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(id.id) ?? ''
  }

  private async openDm(createIfMissing: boolean = false): Promise<void> {
    const roomId = await this.vm.startDm(createIfMissing)
    if (roomId) {
      this.pathStack.pushPathByName('LoadingRoomPage', { roomId: roomId } as RouteArgs)
      this.vm.clearDm()
    }
  }

  @Builder
  private backButton() { ElementBackButton({ uiOnClick: () => this.pathStack.pop() }) }

  @Builder
  private header() {
    Column() {
      ElementAvatar({ avatarData: { id: this.vm.userId, name: this.vm.userName, url: this.vm.avatarUrl, size: 96 },
        avatarType: 'User', forcedAvatarSize: 96 })
        .onClick(() => {
          if (this.vm.avatarUrl) {
            // TODO(data-layer) Media viewer requires its host callback and authenticated media URL.
            this.pathStack.pushPathByName('MediaViewerPage', { avatarUrl: this.vm.avatarUrl,
              username: this.vm.userName || this.vm.userId } as RouteArgs)
          }
        })
      if (this.vm.userName) {
        Text(this.vm.userName).fontSize(24).fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.compound_text_primary')).textAlign(TextAlign.Center).margin({ top: 24 })
      }
      if (this.vm.displayedStatus) {
        Text(this.vm.displayedStatus).fontSize(17).fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.compound_text_secondary')).textAlign(TextAlign.Center).margin({ top: 12 })
      }
      Text(this.vm.userId).fontSize(17).fontColor($r('app.color.compound_text_secondary'))
        .textAlign(TextAlign.Center).margin({ top: 12 }).onClick(() => {
          // UNWIRED: UserProfileView.kt:85 — CopyToClipboard requires the host clipboard service.
        })
      if (this.vm.verificationState === 'VERIFIED') {
        Row({ space: 6 }) {
          Image($r('app.media.ic_compound_verified')).width(20).height(20).supportSvg2(true)
          Text($r('app.string.common_verified')).fontSize(14)
        }.margin({ top: 12 }).padding({ left: 12, right: 12, top: 6, bottom: 6 })
          .borderRadius(16).backgroundColor($r('app.color.compound_bg_accent_rest'))
      } else if (this.vm.verificationState === 'VERIFICATION_VIOLATION') {
        Text($r('app.string.crypto_identity_change_profile_pin_violation', this.vm.userName || this.vm.userId))
          .fontSize(14).fontColor($r('app.color.compound_text_critical_primary'))
          .margin({ top: 16, bottom: 16 })
        Button($r('app.string.crypto_identity_change_withdraw_verification_action'))
          .width('100%').onClick(() => {
            // UNWIRED: UserProfileHeaderSection.kt:119 — WithdrawVerification needs RoomMemberDetails presenter.
          })
      }
    }.width('100%').alignItems(HorizontalAlign.Center)
      .padding({ left: 16, right: 16, bottom: 40 })
  }

  @Builder
  private verifyLabel() { Text($r('app.string.common_verify_user')) }

  @Builder
  private blockLabel() {
    Text(this.vm.isBlocked ? $r('app.string.screen_dm_details_unblock_user') :
      $r('app.string.screen_dm_details_block_user'))
      .fontColor(this.vm.isBlocked ? $r('app.color.compound_text_primary') :
        $r('app.color.compound_text_critical_primary'))
  }

  @Builder
  private action(icon: Resource, label: Resource, kind: string) {
    Column({ space: 8 }) {
      Image(icon).width(24).height(24).supportSvg2(true)
        .colorFilter(tintFilter($r('app.color.compound_icon_primary')))
      Text(label).fontSize(14).fontColor($r('app.color.compound_text_primary'))
    }.width(72).alignItems(HorizontalAlign.Center)
      .onClick(() => {
        if (kind === 'message') { this.openDm() }
        else if (kind === 'share') {
          // TODO(data-layer) Share the Matrix permalink from UserProfileNodeHelper.
        } else {
          // TODO(data-layer) Forward CallIntent and dmRoomId to the call host.
        }
      })
  }

  @Builder
  private actions() {
    Row() {
      if (!this.vm.isCurrentUser) {
        this.action($r('app.media.ic_compound_chat'), $r('app.string.action_message'), 'message')
      }
      if (this.vm.canCall) {
        this.action($r('app.media.ic_compound_voice_call'), $r('app.string.action_call'), 'audio')
        this.action($r('app.media.ic_compound_video_call'), $r('app.string.common_video'), 'video')
      }
      this.action($r('app.media.ic_compound_share_android'), $r('app.string.action_share'), 'share')
    }.width('100%').justifyContent(FlexAlign.SpaceEvenly).padding({ left: 16, right: 16 })
  }

  @Builder
  private blockControls() {
    if (!this.vm.isCurrentUser) {
      if (this.vm.verificationState === 'UNVERIFIED') {
        ElementListItem({ leadingContent: $r('app.media.ic_compound_lock'),
          content: () => { this.verifyLabel() },
          uiOnClick: () => {
            // TODO(data-layer) Start verification flow with userId via host callback.
          } })
      }
      ElementListItem({ leadingContent: $r('app.media.ic_compound_block'),
        content: () => { this.blockLabel() },
        uiEnabled: !this.vm.blockLoading, uiOnClick: () => this.vm.requestBlock() })
    }
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        Column() {
          ElementTopAppBar({ navigationIcon: () => { this.backButton() } })
          Scroll() {
            Column() {
              this.header()
              this.actions()
              Column().height(26)
              this.blockControls()
            }.width('100%').alignItems(HorizontalAlign.Start)
          }.layoutWeight(1).align(Alignment.TopStart)
          if (this.vm.snackbar) {
            Text(this.vm.snackbar).fontSize(14).padding(12)
          }
        }.width('100%').height('100%')
        if (this.vm.confirmation === 'block' || this.vm.confirmation === 'unblock') {
          ElementConfirmationDialog({
            title: this.str(this.vm.confirmation === 'block' ? $r('app.string.screen_dm_details_block_user') :
              $r('app.string.screen_dm_details_unblock_user')),
            content: this.str(this.vm.confirmation === 'block' ? $r('app.string.screen_dm_details_block_alert_description') :
              $r('app.string.screen_dm_details_unblock_alert_description')),
            submitText: this.str(this.vm.confirmation === 'block' ? $r('app.string.screen_dm_details_block_alert_action') :
              $r('app.string.screen_dm_details_unblock_alert_action')),
            onSubmitClick: () => this.vm.confirmBlock(), onDismiss: () => this.vm.dismissConfirmation()
          })
        }
        if (this.vm.blockError || this.vm.startDmState === 'error') {
          ElementRetryDialog({ content: this.str(this.vm.blockError ? $r('app.string.error_unknown') :
            $r('app.string.screen_start_chat_error_starting_chat')),
            onDismiss: () => { this.vm.clearBlockError(); this.vm.clearDm() },
            onRetry: () => { if (this.vm.blockError) { this.vm.retryBlock() } else { this.openDm() } } })
        }
        if (this.vm.startDmState === 'progress') {
          ElementProgressDialog({ text: this.str($r('app.string.common_starting_chat')) })
        }
        if (this.vm.startDmState === 'confirm') {
          ElementConfirmationDialog({ title: this.str($r('app.string.screen_bottom_sheet_create_dm_unknown_user_title')),
            content: this.str($r('app.string.screen_bottom_sheet_create_dm_unknown_user_content')),
            submitText: this.str($r('app.string.screen_bottom_sheet_create_dm_confirmation_button_title')),
            onSubmitClick: () => this.openDm(true), onDismiss: () => this.vm.clearDm() })
        }
      }.width('100%').height('100%')
    }.hideTitleBar(true).backgroundColor(elementTheme.canvas())
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack
        const params = ctx.pathInfo.param as UserProfilePageParams
        if (params && params.userId) { this.vm.load(params) }
      })
  }
}
