import { RouteArgs } from './model/RouteArgs'
import { systemShare } from '@kit.ShareKit'
import { uniformTypeDescriptor } from '@kit.ArkData'
import { common } from '@kit.AbilityKit'
import { StartChatPageViewModel } from './viewmodel/StartChatPageViewModel'
import { elementTheme } from '../components/ElementTheme'
import { tintFilter } from '../components/IconTint'
import { MatrixUser } from '../components/MatrixUserRow/MatrixUserRowModels'
import { ElementTopAppBar } from '../components/TopAppBar/TopAppBar'
import { ElementBackButton } from '../components/BackButton/BackButton'
import { ElementSearchBar } from '../components/SearchBar/SearchBar'
import { ElementAvatar } from '../components/Avatar/Avatar'
import { ElementButton } from '../components/Button/Button'
import { ElementIconTitleSubtitleMolecule } from '../components/IconTitleSubtitleMolecule/IconTitleSubtitleMolecule'
import { ElementMatrixUserRow } from '../components/MatrixUserRow/MatrixUserRow'
import { ElementProgressDialog } from '../components/ProgressDialog/ProgressDialog'
import { ElementRetryDialog } from '../components/RetryDialog/RetryDialog'

@Builder
export function StartChatPageBuilder() {
  StartChatPage()
}

@ComponentV2
export struct StartChatPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: StartChatPageViewModel = new StartChatPageViewModel()
  @Local joining: boolean = false

  aboutToDisappear(): void {
    this.vm.dispose()
  }

  private str(id: Resource): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(id.id) ?? ''
  }

  private async share(): Promise<void> {
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext
      const data = new systemShare.SharedData({
        utd: uniformTypeDescriptor.UniformDataType.PLAIN_TEXT,
        content: context.resourceManager.getStringSync($r('app.string.invite_friends_text').id,
          this.str($r('app.string.app_name')), this.vm.inviteLink)
      })
      await new systemShare.ShareController(data).show(context, {
        selectionMode: systemShare.SelectionMode.SINGLE, previewMode: systemShare.SharePreviewMode.DEFAULT
      })
    } catch {
      this.getUIContext().getPromptAction().showToast({ message: $r('app.string.error_unknown') })
    }
  }

  private open(room: string): void {
    const servers: string[] = this.joining ? [this.vm.address.substring(this.vm.address.indexOf(':') + 1)] : []
    this.joining = false
    this.pathStack.replacePathByName('LoadingRoomPage', { roomIdOrAlias: room, serverNames: servers })
  }

  private setAddress(value: string, submit: boolean): void {
    this.vm.updateAddress(value, submit, (room: string) => {
      if (this.joining) { this.open(room) }
    })
  }

  @Builder
  closeIcon() {
    ElementBackButton({ imageVector: $r('app.media.ic_compound_close'), uiOnClick: () => { this.pathStack.pop() } })
  }

  @Builder
  action(icon: Resource, label: Resource, tap: () => void) {
    Row({ space: 16 }) {
      Image(icon).width(24).height(24).supportSvg2(true).colorFilter(tintFilter($r('app.color.compound_icon_secondary')))
      Text(label).fontSize(17).fontColor($r('app.color.compound_text_primary')).layoutWeight(1)
    }.height(56).width('100%').padding({ left: 16, right: 16 }).onClick(tap)
  }

  @Builder
  addressSheet() {
    Column() {
      Text($r('app.string.screen_start_chat_join_room_by_address_action')).fontSize(14)
        .fontColor($r('app.color.compound_text_secondary'))
      TextInput({ text: this.vm.address, placeholder: $r('app.string.screen_start_chat_join_room_by_address_placeholder') })
        .defaultFocus(true).enterKeyType(EnterKeyType.Go).onChange((value: string) => this.setAddress(value, false))
        .onSubmit(() => this.setAddress(this.vm.address, true))
      if (this.vm.addressState === 'found') {
        Text($r('app.string.screen_start_chat_join_room_by_address_room_found')).fontSize(14)
          .fontColor($r('app.color.compound_text_success_primary'))
      } else if (this.vm.addressState === 'invalid' || this.vm.addressState === 'missing') {
        Text(this.vm.addressState === 'invalid' ? $r('app.string.screen_start_chat_join_room_by_address_invalid_address') :
          $r('app.string.screen_start_chat_join_room_by_address_room_not_found')).fontSize(14)
          .fontColor($r('app.color.compound_text_critical_primary'))
      } else {
        Text($r('app.string.screen_start_chat_join_room_by_address_supporting_text')).fontSize(14)
          .fontColor($r('app.color.compound_text_secondary'))
      }
      ElementButton({ fullWidth: true, text: $r('app.string.action_continue'), showProgress: this.vm.addressState === 'resolving',
        uiOnClick: () => this.setAddress(this.vm.address, true) }).margin({ top: 24 })
    }.width('100%').alignItems(HorizontalAlign.Start).padding(16)
  }

  @Builder
  inviteSheet() {
    Column() {
      if (!this.vm.selected.displayName) {
        ElementIconTitleSubtitleMolecule({ title: this.str($r('app.string.screen_bottom_sheet_create_dm_unknown_user_title')),
          subTitle: this.str($r('app.string.screen_bottom_sheet_create_dm_unknown_user_content')),
          iconStyle: $r('app.media.ic_compound_user_add_solid') }).padding({ left: 16, right: 16, bottom: 16 })
        ElementMatrixUserRow({ matrixUser: this.vm.selected })
        Row({ space: 16 }) {
          Column() {
            ElementButton({ text: $r('app.string.action_cancel'), variant: 'Outlined', fullWidth: true,
            uiOnClick: () => { this.vm.confirming = false } })
          }.layoutWeight(1)
          Column() {
            ElementButton({ text: $r('app.string.action_continue'), fullWidth: true,
            uiOnClick: () => this.vm.start((room: string) => this.open(room)) })
          }.layoutWeight(1)
        }.width('100%').margin({ top: 32, bottom: 32 })
      } else {
        ElementAvatar({ avatarData: { id: this.vm.selected.userId, name: this.vm.selected.displayName,
          url: this.vm.selected.avatarUrl, size: 64 } })
        Text($r('app.string.screen_bottom_sheet_create_dm_title')).fontSize(20).fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.compound_text_primary')).textAlign(TextAlign.Center).margin({ top: 16 })
        Text($r('app.string.screen_bottom_sheet_create_dm_message', this.vm.selected.displayName + ' (' + this.vm.selected.userId + ')'))
          .fontColor($r('app.color.compound_text_secondary')).textAlign(TextAlign.Center).margin({ top: 8, bottom: 40 })
        ElementButton({ fullWidth: true, leadingIcon: $r('app.media.ic_compound_user_add'),
          text: $r('app.string.screen_bottom_sheet_create_dm_confirmation_button_title'),
          uiOnClick: () => this.vm.start((room: string) => this.open(room)) })
        ElementButton({ fullWidth: true, text: $r('app.string.action_cancel'), variant: 'Text',
          uiOnClick: () => { this.vm.confirming = false } }).margin({ top: 16 })
      }
    }.width('100%').padding({ left: 16, top: 24, right: 16, bottom: 16 })
  }

  @Builder
  people() {
    ForEach(this.vm.active ? this.vm.results : this.vm.recent, (user: MatrixUser) => {
      ListItem() {
        ElementMatrixUserRow({ matrixUser: user }).padding({ left: 16, right: 16, top: 12, bottom: 12 })
      }.onClick(() => {
        this.getUIContext().getFocusController().clearFocus()
        this.vm.select(user, (room: string) => this.open(room))
      })
    }, (user: MatrixUser) => JSON.stringify(user))
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        Column() {
          if (!this.vm.active) {
            ElementTopAppBar({ titleStr: this.str($r('app.string.action_start_chat')), navigationIcon: () => { this.closeIcon() } })
          }
          ElementSearchBar({ queryState: this.vm.query, active: this.vm.active,
            placeHolderTitle: this.str($r('app.string.common_search_for_someone')),
            onQueryChange: (value: string) => this.vm.search(value),
            onActiveChange: (active: boolean) => {
              this.vm.active = active
              if (!active) { this.getUIContext().getFocusController().clearFocus() }
            } }).padding({ left: this.vm.active ? 0 : 16 })
          if (this.vm.active) {
            if (this.vm.loading) {
              LoadingProgress().width(40).height(40).margin({ top: 16 })
            } else if (this.vm.query.trim().length && !this.vm.results.length) {
              Text($r('app.string.search_no_results_title')).fontSize(20).fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.compound_text_primary')).margin({ top: 32 })
              Text($r('app.string.search_no_results_subtitle', this.vm.query)).textAlign(TextAlign.Center)
                .fontColor($r('app.color.compound_text_secondary')).padding(16)
            } else {
              List() {
                this.people()
              }.layoutWeight(1).width('100%').divider({ strokeWidth: 1, color: $r('app.color.compound_border_disabled') })
            }
          } else {
            List() {
              ListItem() {
                this.action($r('app.media.ic_compound_plus'), $r('app.string.screen_create_room_action_create_room'),
                  () => this.pathStack.pushPathByName('ConfigureRoomPage', { isSpace: false } as RouteArgs))
              }
              ListItem() {
                this.action($r('app.media.ic_compound_list_bulleted'), $r('app.string.screen_room_directory_search_title'),
                  () => this.pathStack.pushPathByName('RoomDirectoryPage', undefined))
              }
              ListItem() {
                // BUILDER-STATIC: application name is fixed by the build variant.
                this.action($r('app.media.ic_compound_share_android'),
                  $r('app.string.action_invite_friends_to_app', this.str($r('app.string.app_name'))), () => { this.share() })
              }
              ListItem() {
                this.action($r('app.media.ic_compound_room'), $r('app.string.screen_start_chat_join_room_by_address_action'), () => {
                  // OVERLAY: ModalBottomSheet
                  this.setAddress('', false)
                  this.joining = true
                })
              }
              if (this.vm.recent.length > 0) {
                ListItem() {
                  Text($r('app.string.common_suggestions')).fontSize(14).fontColor($r('app.color.compound_text_secondary')).padding(16)
                }
                this.people()
              }
            }.layoutWeight(1).width('100%').margin({ top: 8 })
          }
        }.width('100%').height('100%')
        .bindSheet(this.joining, this.addressSheet, { height: SheetSize.FIT_CONTENT, showClose: false, backgroundColor: elementTheme.canvas(), onDisappear: () => { this.joining = false } })
        // OVERLAY: ProgressDialog
        if (this.vm.progress) {
          ElementProgressDialog({ text: this.str($r('app.string.common_starting_chat')) })
        }
        // OVERLAY: RetryDialog
        if (this.vm.retry) {
          ElementRetryDialog({ content: this.str($r('app.string.screen_start_chat_error_starting_chat')),
            onRetry: () => this.vm.start((room: string) => this.open(room)), onDismiss: () => { this.vm.retry = false } })
        }
      }.width('100%').height('100%')
      .bindSheet(this.vm.confirming, this.inviteSheet, { height: SheetSize.FIT_CONTENT, showClose: false, backgroundColor: elementTheme.canvas(),
        onDisappear: () => { this.vm.confirming = false } })
    }.hideTitleBar(true).backgroundColor(elementTheme.canvas())
    .onReady((ctx: NavDestinationContext) => { this.pathStack = ctx.pathStack })
    .onBackPressed(() => {
      if (this.vm.progress) { return true }
      if (this.vm.retry) { this.vm.retry = false; return true }
      if (!this.vm.active) { return false }
      this.getUIContext().getFocusController().clearFocus()
      this.vm.active = false
      return true
    })
  }
}
