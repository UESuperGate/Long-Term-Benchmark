import { ElementHeaderFooterPage } from '../components/HeaderFooterPage/HeaderFooterPage'
import { ElementTopAppBar } from '../components/TopAppBar/TopAppBar'
import { ElementBackButton } from '../components/BackButton/BackButton'
import { ElementAvatar } from '../components/Avatar/Avatar'
import { ElementButton } from '../components/Button/Button'
import { ElementAnnouncement } from '../components/Announcement/Announcement'
import { ElementRetryDialog } from '../components/RetryDialog/RetryDialog'
import { ElementConfirmationDialog } from '../components/ConfirmationDialog/ConfirmationDialog'
import { ElementRoomPreviewOrganism } from '../components/RoomPreviewOrganism/RoomPreviewOrganism'
import { ElementRoomPreviewTitleAtom } from '../components/RoomPreviewTitleAtom/RoomPreviewTitleAtom'
import { ElementRoomPreviewDescriptionAtom } from '../components/RoomPreviewDescriptionAtom/RoomPreviewDescriptionAtom'
import { ElementCopiableTextAtom } from '../components/CopiableTextAtom/CopiableTextAtom'
import { ElementMembersCountMolecule } from '../components/MembersCountMolecule/MembersCountMolecule'
import { ElementSpaceMembersView } from '../components/SpaceMembersView/SpaceMembersView'
import { ElementSpaceInfoRow } from '../components/SpaceInfoRow/SpaceInfoRow'
import { ElementButtonRowMolecule } from '../components/ButtonRowMolecule/ButtonRowMolecule'
import { elementTheme } from '../components/ElementTheme'
import { tintFilter } from '../components/IconTint'
import { JoinRoomPageViewModel, JoinRoomParams } from './viewmodel/JoinRoomPageViewModel'
import { ElementProgressDialog } from './components/ProgressDialog/ProgressDialog'
import { ElementAsyncActionErrorDialog } from './components/ErrorDialog8/ErrorDialog8'

@Builder
export function JoinRoomPageBuilder() { JoinRoomPage() }

@ComponentV2
export struct JoinRoomPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: JoinRoomPageViewModel = new JoinRoomPageViewModel()

  private str(id: Resource): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(id.id) ?? ''
  }

  private formatted(id: Resource, value: string): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(id.id, value) ?? ''
  }

  private async run(action: string): Promise<void> {
    if (action === 'join') await this.vm.join()
    else if (action === 'knock') await this.vm.knock()
    else if (action === 'cancelKnock') await this.vm.cancelKnock()
    else if (action === 'forget') await this.vm.forget()
    else if (action === 'accept') await this.vm.accept()
    else if (action === 'decline') await this.vm.decline()
    if (this.vm.completedRoomId) this.pathStack.replacePathByName('MessagesPage', { roomId: this.vm.completedRoomId })
    else if (this.vm.closeRequested) this.pathStack.pop()
  }

  @Builder
  private backButton() { ElementBackButton({ uiOnClick: () => this.pathStack.pop() }) }

  @Builder
  private topBar() {
    if (this.vm.content === 'loaded' && this.vm.status === 'knocked' && this.vm.preview.name) {
      Row({ space: 8 }) {
        ElementBackButton({ uiOnClick: () => this.pathStack.pop() })
        ElementAvatar({ avatarData: { id: this.vm.preview.roomId, name: this.vm.preview.name,
          url: this.vm.preview.avatarUrl, size: 32 }, avatarType: 'Room', forcedAvatarSize: 32 })
        Text(this.vm.preview.name).fontSize(17).fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.compound_text_primary')).maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }.height(64).width('100%').padding({ left: 8 })
    } else {
      ElementTopAppBar({ navigationIcon: (): void => this.backButton() })
    }
  }

  @Builder
  private previewAvatar() {
    if (this.vm.content === 'unknown') {
      Stack() {
        Image($r('app.media.ic_compound_visibility_off')).width(24).height(24).supportSvg2(true)
          .colorFilter(tintFilter($r('app.color.compound_icon_primary')))
      }.width(80).height(80).borderRadius(40).backgroundColor($r('app.color.compound_bg_subtle_secondary'))
    } else if (this.vm.content === 'loaded') {
      ElementAvatar({ avatarData: { id: this.vm.preview.roomId, name: this.vm.preview.name,
        url: this.vm.preview.avatarUrl, size: 80 }, avatarType: this.vm.preview.isSpace ? 'Space' : 'Room',
        forcedAvatarSize: 80, hideImage: this.vm.hideInviteAvatars && this.vm.status === 'invited' })
    } else {
      Row().width(80).height(80).borderRadius(40).backgroundColor($r('app.color.compound_bg_subtle_secondary'))
    }
  }

  @Builder
  private previewTitle() {
    if (this.vm.content === 'unknown') {
      ElementRoomPreviewTitleAtom({ title: $r('app.string.screen_join_room_title_no_preview') })
    } else if (this.vm.content === 'loaded') {
      ElementRoomPreviewTitleAtom({ title: this.vm.preview.name ?? $r('app.string.common_no_room_name'),
        fontStyle: this.vm.preview.name ? FontStyle.Normal : FontStyle.Italic })
    } else if (this.vm.roomIdOrAlias.startsWith('#')) {
      ElementCopiableTextAtom({ text: this.vm.roomIdOrAlias })
    } else {
      Row().width(200).height(22).borderRadius(5).backgroundColor($r('app.color.compound_bg_subtle_secondary'))
    }
  }

  @Builder
  private previewSubtitle() {
    if (this.vm.content === 'loading') {
      LoadingProgress().width(24).height(24).margin({ top: 8 })
    } else if (this.vm.content === 'loaded') {
      if (this.vm.preview.alias) { ElementCopiableTextAtom({ text: this.vm.preview.alias }) }
      if (this.vm.preview.isSpace) {
        ElementSpaceInfoRow({ leftText: this.vm.preview.isPublicSpace ?
          this.str($r('app.string.common_public')) : this.str($r('app.string.common_private')) })
      }
    }
  }

  @Builder
  private previewDescription() {
    ElementRoomPreviewDescriptionAtom({ description: this.vm.preview.topic ?? '',
      maxLines: this.vm.status === 'canJoin' ? 2147483647 : 2 })
  }

  @Builder
  private previewMembers() {
    if (this.vm.preview.memberCount !== undefined) {
      if (this.vm.preview.isSpace) {
        ElementSpaceMembersView({ heroes: [], numberOfMembers: this.vm.preview.memberCount })
      } else {
        ElementMembersCountMolecule({ memberCount: this.vm.preview.memberCount })
      }
    }
  }

  @Builder
  private preview() {
    ElementRoomPreviewOrganism({ avatar: (): void => this.previewAvatar(), title: (): void => this.previewTitle(),
      subtitle: (): void => this.previewSubtitle(), description: (): void => this.previewDescription(),
      memberCount: (): void => this.previewMembers() })
  }

  @Builder
  private inviter() {
    if (this.vm.preview.inviterName) {
      Column() {
        Text($r('app.string.screen_join_room_invited_by')).fontSize(14)
          .fontColor($r('app.color.compound_text_secondary'))
        ElementAvatar({ avatarData: { id: this.vm.preview.inviterId ?? '', name: this.vm.preview.inviterName,
          url: this.vm.preview.inviterAvatarUrl, size: 64 }, avatarType: 'User', forcedAvatarSize: 64,
          hideImage: this.vm.hideInviteAvatars })
          .margin({ top: 8 })
        Text(this.vm.preview.inviterName).fontSize(17).fontColor($r('app.color.compound_text_primary'))
          .margin({ top: 8 })
        Text(this.vm.preview.inviterId ?? '').fontSize(14).fontColor($r('app.color.compound_text_secondary'))
          .margin({ top: 4 })
      }.width('100%').alignItems(HorizontalAlign.Center).padding({ top: 16, bottom: 16 })
    }
  }

  @Builder
  private content() {
    if (this.vm.content === 'loaded' && this.vm.status === 'knocked') {
      Column({ space: 12 }) {
        Image($r('app.media.ic_compound_check_circle_solid')).width(64).height(64).supportSvg2(true)
        Text($r('app.string.screen_join_room_knock_sent_title')).fontSize(24).fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.compound_text_primary')).textAlign(TextAlign.Center)
        Text($r('app.string.screen_join_room_knock_sent_description')).fontSize(16)
          .fontColor($r('app.color.compound_text_secondary')).textAlign(TextAlign.Center)
      }.width('100%').alignItems(HorizontalAlign.Center).padding({ left: 8, right: 8 })
    } else {
      Scroll() {
        Column() {
          this.preview()
          if (this.vm.content === 'loaded' && this.vm.status === 'invited') { this.inviter() }
          if (this.vm.content === 'loaded' && this.vm.status === 'canKnock') {
            TextArea({ text: this.vm.knockMessage }).height(92).maxLength(500)
              .backgroundColor($r('app.color.compound_bg_subtle_secondary'))
              .onChange((value: string) => this.vm.setKnockMessage(value))
              .margin({ top: 24 })
            Text(this.vm.knockMessage.length > 0 ? `${this.vm.knockMessage.length}/500` :
              this.str($r('app.string.screen_join_room_knock_message_description')))
              .fontSize(12).fontColor($r('app.color.compound_text_secondary'))
              .width('100%').textAlign(TextAlign.End)
          }
        }.width('100%').alignItems(HorizontalAlign.Center)
      }.width('100%').align(Alignment.TopStart)
    }
  }

  @Builder
  private footer() {
    Column() {
      if (this.vm.status === 'invited') {
        ElementButtonRowMolecule({ horizontalArrangement: FlexAlign.SpaceBetween, content: (): void => this.inviteButtons() })
        Blank().height(24)
        ElementButton({ text: $r('app.string.screen_join_room_decline_and_block_button_title'),
          variant: 'Text', destructive: true, fullWidth: true,
          uiOnClick: () => this.vm.requestDecline(true) })
      } else if (this.vm.status === 'canJoin' || this.vm.status === 'unknown' || this.vm.status === 'restricted') {
        if (this.vm.status === 'restricted' || this.vm.status === 'unknown') {
          ElementAnnouncement({ title: this.str($r('app.string.screen_join_room_join_restricted_message')),
            type: 'Info' })
          Blank().height(24)
        }
        ElementButton({ text: $r('app.string.screen_join_room_join_action'), fullWidth: true,
          uiOnClick: () => this.run('join') })
      } else if (this.vm.status === 'canKnock') {
        ElementButton({ text: $r('app.string.screen_join_room_knock_action'), fullWidth: true,
          uiOnClick: () => this.run('knock') })
      } else if (this.vm.status === 'knocked') {
        ElementButton({ text: $r('app.string.screen_join_room_cancel_knock_action'), fullWidth: true,
          variant: 'Outlined', uiOnClick: () => this.vm.requestCancelKnock() })
      } else if (this.vm.status === 'needInvite') {
        ElementAnnouncement({ title: this.str($r('app.string.screen_join_room_invite_required_message')),
          type: 'Info' })
      } else if (this.vm.status === 'banned') {
        ElementAnnouncement({ title: this.vm.preview.banSender ?
          this.formatted($r('app.string.screen_join_room_ban_by_message'), this.vm.preview.banSender) :
          this.str($r('app.string.screen_join_room_ban_message')),
          description: this.vm.preview.banReason ?
            this.formatted($r('app.string.screen_join_room_ban_reason'), this.vm.preview.banReason.replace(/\.$/, '')) : undefined,
          type: 'Error' })
        Blank().height(24)
        ElementButton({ text: $r('app.string.screen_join_room_forget_action'), fullWidth: true,
          uiOnClick: () => this.run('forget') })
      } else if (this.vm.status === 'unauthorized') {
        ElementAnnouncement({ title: this.str($r('app.string.screen_join_room_fail_message')),
          description: this.str($r('app.string.screen_join_room_fail_reason')), type: 'Error' })
        Blank().height(24)
        ElementButton({ text: $r('app.string.action_ok'), fullWidth: true,
          uiOnClick: () => this.pathStack.pop() })
      }
    }.width('100%').padding({ top: 8 })
  }

  @Builder
  private inviteButtons() {
    Row({ space: 20 }) {
      ElementButton({ text: $r('app.string.action_decline'), uiSize: 'LargeLowPadding',
        leadingIcon: $r('app.media.ic_compound_close'), variant: 'Outlined',
        uiOnClick: () => this.vm.requestDecline(false) })
      ElementButton({ text: $r('app.string.action_accept'), uiSize: 'LargeLowPadding',
        leadingIcon: $r('app.media.ic_compound_check'), uiOnClick: () => this.run('accept') })
    }.width('100%').justifyContent(FlexAlign.SpaceBetween)
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        ElementHeaderFooterPage({ containerColor: Color.Transparent,
          contentPadding: { left: 16, right: 16, top: 24, bottom: 24 },
          topBar: (): void => this.topBar(), content: (): void => this.content(), footer: (): void => this.footer() })
        if (this.vm.showRetry) {
          ElementRetryDialog({ title: this.str($r('app.string.screen_join_room_loading_alert_title')),
            content: this.str($r('app.string.error_network_or_server_issue')),
            onRetry: () => this.vm.retry(), onDismiss: () => { this.vm.showRetry = false; this.pathStack.pop() } })
        }
        if (this.vm.showCancelKnock) {
          ElementConfirmationDialog({ title: this.str($r('app.string.screen_join_room_cancel_knock_alert_title')),
            content: this.str($r('app.string.screen_join_room_cancel_knock_alert_description')),
            submitText: this.str($r('app.string.screen_join_room_cancel_knock_alert_confirmation')),
            cancelText: this.str($r('app.string.action_no')),
            onSubmitClick: () => this.run('cancelKnock'), onDismiss: () => this.vm.dismissCancelKnock() })
        }
        if (this.vm.showDecline) {
          ElementConfirmationDialog({ title: this.str(this.vm.declineAndBlock ?
            $r('app.string.screen_join_room_decline_and_block_alert_title') :
            $r('app.string.screen_invites_decline_chat_title')),
            content: this.formatted($r('app.string.screen_invites_decline_chat_message'), this.vm.preview.name ?? ''),
            submitText: this.str(this.vm.declineAndBlock ?
              $r('app.string.screen_join_room_decline_and_block_alert_confirmation') : $r('app.string.action_decline')),
            cancelText: this.str($r('app.string.action_cancel')),
            onSubmitClick: () => this.run('decline'), onDismiss: () => this.vm.dismissDecline() })
        }
        if (this.vm.actionInProgress) { ElementProgressDialog({}) }
        if (this.vm.showActionError) {
          ElementAsyncActionErrorDialog({ title: this.str($r('app.string.common_something_went_wrong')),
            content: this.vm.actionError || this.str($r('app.string.error_network_or_server_issue')),
            onErrorDismiss: () => this.vm.clearAction() })
        }
      }.width('100%').height('100%')
    }.hideTitleBar(true).backgroundColor(elementTheme.canvas())
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack
        const params = ctx.pathInfo.param as JoinRoomParams | undefined
        this.vm.load(params)
        this.vm.refresh()
      })
  }
}
