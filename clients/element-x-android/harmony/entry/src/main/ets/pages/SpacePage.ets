import { RouteArgs } from './model/RouteArgs'
import { ElementAvatar } from '../components/Avatar/Avatar'
import { ElementTopAppBar } from '../components/TopAppBar/TopAppBar'
import { ElementBackButton } from '../components/BackButton/BackButton'
import { ElementButton } from '../components/Button/Button'
import { ElementButtonColumnMolecule } from '../components/ButtonColumnMolecule/ButtonColumnMolecule'
import { ElementIconTitleSubtitleMolecule } from '../components/IconTitleSubtitleMolecule/IconTitleSubtitleMolecule'
import { ElementSpaceHeaderView } from '../components/SpaceHeaderView/SpaceHeaderView'
import { ElementSpaceRoomItemView } from '../components/SpaceRoomItemView/SpaceRoomItemView'
import { ElementInviteButtonsRowMolecule } from '../components/InviteButtonsRowMolecule/InviteButtonsRowMolecule'
import { ElementJoinButton } from '../components/JoinButton/JoinButton'
import { ElementHorizontalDivider } from '../components/HorizontalDivider/HorizontalDivider'
import { ElementConfirmationDialog } from '../components/ConfirmationDialog/ConfirmationDialog'
import { ElementClickableLinkText } from '../components/ClickableLinkText/ClickableLinkText'
import { ElementAsyncIndicatorHost } from '../components/AsyncIndicatorHost/AsyncIndicatorHost'
import { systemShare } from '@kit.ShareKit'
import { uniformTypeDescriptor } from '@kit.ArkData'
import { common } from '@kit.AbilityKit'
import { elementTheme } from '../components/ElementTheme'
import { tintFilter } from '../components/IconTint'
import { SpaceRoom } from '../components/SpaceRoomItemView/SpaceRoomItemViewModels'
import { SpaceParams } from './model/SpacePage/SpaceParams'
import { SpacePageViewModel } from './viewmodel/SpacePageViewModel'

@Builder
export function SpacePageBuilder() {
  SpacePage()
}

@ComponentV2
export struct SpacePage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: SpacePageViewModel = new SpacePageViewModel()
  @Local menu: boolean = false
  @Local topic: boolean = false
  @Local leave: boolean = false

  private str(res: Resource): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(res.id) ?? ''
  }

  private open(room: SpaceRoom, accepted: boolean = false): void {
    if (this.vm.managing) {
      this.vm.toggle(String(room.roomId))
    } else {
      this.pathStack.pushPathByName('LoadingRoomPage', { roomId: String(room.roomId),
        viaParameters: accepted ? [] : room.via, isSpace: room.roomType === 'Space', name: room.displayName } as RouteArgs)
    }
  }

  private navigate(target: string): void {
    this.pathStack.pushPathByName(target, { roomId: this.vm.info.roomId, spaceId: this.vm.info.roomId, isSpace: true } as RouteArgs)
  }

  private share(): void {
    // TODO(data-layer) Request the canonical permalink from the Matrix room.
    const link = 'https://matrix.to/#/' + (this.vm.info.alias ?? this.vm.info.roomId ?? '')
    const data = new systemShare.SharedData({ utd: uniformTypeDescriptor.UniformDataType.PLAIN_TEXT, content: link })
    const controller = new systemShare.ShareController(data)
    controller.show(this.getUIContext().getHostContext() as common.UIAbilityContext, {
      selectionMode: systemShare.SelectionMode.SINGLE, previewMode: systemShare.SharePreviewMode.DEFAULT
    }).catch(() => {
      this.getUIContext().getPromptAction().showToast({ message: $r('app.string.error_no_compatible_app_found') })
    })
  }

  @Builder
  icon(res: Resource, critical: boolean = false) {
    Image(res).width(24).height(24).supportSvg2(true).colorFilter(tintFilter(critical ?
      $r('app.color.compound_icon_critical_primary') : $r('app.color.compound_icon_secondary')))
  }

  @Builder
  option(text: Resource, icon: Resource, action: () => void, critical: boolean = false) {
    Row({ space: 12 }) {
      this.icon(icon, critical)
      Text(text).fontSize(16).fontColor(critical ? $r('app.color.compound_text_critical_primary') :
        $r('app.color.compound_text_primary'))
    }.padding({ left: 16, right: 16 }).constraintSize({ minHeight: 48 }).width('100%')
    .onClick(() => {
      this.menu = false
      action()
    })
  }

  @LocalBuilder
  options() {
    Column() {
      if (this.vm.info.canEdit) {
        this.option($r('app.string.action_create_room'), $r('app.media.ic_compound_plus'), () => this.navigate('ConfigureRoomPage'))
        this.option($r('app.string.action_add_existing_rooms'), $r('app.media.ic_compound_room'), () => this.navigate('RoomDirectoryPage'))
        if (this.vm.rooms.some((item: SpaceRoom) => item.roomType !== 'Space')) {
          this.option($r('app.string.action_manage_rooms'), $r('app.media.ic_compound_edit'), () => this.vm.manage(true))
        }
        ElementHorizontalDivider()
      }
      this.option($r('app.string.screen_space_menu_action_members'), $r('app.media.ic_compound_user'), () => this.navigate('RoomMemberListPage'))
      this.option($r('app.string.action_share'), $r('app.media.ic_compound_share_android'), () => this.share())
      if (this.vm.info.canAccessSettings) {
        this.option($r('app.string.common_settings'), $r('app.media.ic_compound_settings'), () => this.navigate('RoomDetailsPage'))
      }
      ElementHorizontalDivider()
      this.option($r('app.string.action_leave_space'), $r('app.media.ic_compound_leave'), () => { this.leave = true }, true)
    }.alignItems(HorizontalAlign.Start).width(280).padding({ top: 8, bottom: 8 })
  }

  @LocalBuilder
  back() {
    ElementBackButton({ imageVector: this.vm.managing ? $r('app.media.ic_compound_close') : $r('app.media.ic_compound_arrow_left'),
      uiOnClick: () => {
        if (this.vm.managing) this.vm.manage(false)
        else this.pathStack.pop()
      } })
  }

  @LocalBuilder
  actions() {
    if (this.vm.managing) {
      ElementButton({ text: $r('app.string.action_remove'), variant: 'Text', uiEnabled: this.vm.selected.length > 0,
        uiOnClick: () => { this.vm.confirm = true } })
    } else {
      Row() {
        this.icon($r('app.media.ic_compound_overflow_vertical'))
      }.padding(12).onClick(() => { this.menu = true })
      .bindMenu(this.menu, this.options, { onDisappear: () => { this.menu = false } })
    }
  }

  @Builder
  bar() {
    if (this.vm.managing) {
      ElementTopAppBar({ navigationIcon: this.back, actions: this.actions, titleStyle: { size: 16, weight: FontWeight.Medium },
        titleStr: this.getUIContext().getHostContext()?.resourceManager.getPluralStringValueSync(
          $r('app.plural.common_selected_count').id, this.vm.selected.length).replace('%1$d', String(this.vm.selected.length)) })
        .transition(TransitionEffect.OPACITY)
    } else {
      Row() {
        this.back()
        Row() {
          ElementAvatar({ avatarType: 'Space', avatarData: { id: this.vm.info.roomId ?? '', name: this.vm.info.name,
            url: this.vm.info.avatarUrl, size: 32 } })
          Text(this.vm.info.name ?? $r('app.string.common_no_space_name')).fontStyle(this.vm.info.name ? FontStyle.Normal : FontStyle.Italic)
            .fontSize(16).fontWeight(FontWeight.Medium).fontColor($r('app.color.compound_text_primary'))
            .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis }).padding({ left: 8, right: 8 }).layoutWeight(1)
        }.layoutWeight(1).margin({ left: 12 }).borderRadius(8).onClick(() => {
          if (this.vm.info.canAccessSettings) this.navigate('RoomDetailsPage')
        })
        this.actions()
      }.height(64).width('100%').padding({ left: 8, right: 4 }).transition(TransitionEffect.OPACITY)
    }
  }

  @LocalBuilder
  description() {
    Scroll() {
      Column({ space: 8 }) {
        Text($r('app.string.common_description')).fontSize(16).fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.compound_text_primary'))
        ElementClickableLinkText({ text: this.vm.info.topic, style: { size: 14 }, color: $r('app.color.compound_text_secondary') })
      }.width('100%').alignItems(HorizontalAlign.Start).padding(16)
    }.align(Alignment.TopStart)
  }

  @LocalBuilder
  buttons() {
    ElementButton({ fullWidth: true, text: $r('app.string.action_add_existing_rooms'), leadingIcon: $r('app.media.ic_compound_plus'),
      uiOnClick: () => this.navigate('RoomDirectoryPage') })
    ElementButton({ fullWidth: true, text: $r('app.string.action_create_room'), variant: 'Outlined',
      uiOnClick: () => this.navigate('ConfigureRoomPage') })
  }

  @LocalBuilder
  selection(room: SpaceRoom) {
    Checkbox().select(this.vm.selected.includes(String(room.roomId))).hitTestBehavior(HitTestMode.None)
  }

  @LocalBuilder
  invite(room: SpaceRoom) {
    ElementInviteButtonsRowMolecule({ onAcceptClick: () => this.vm.join(room, () => this.open(room, true)),
      onDeclineClick: () => { this.vm.decline = room } })
  }

  @LocalBuilder
  join(room: SpaceRoom) {
    ElementJoinButton({ showProgress: this.vm.joining.includes(String(room.roomId)), uiOnClick: () => this.vm.join(room) })
  }

  @Builder
  roomRow(room: SpaceRoom) {
    if (this.vm.managing) {
      ElementSpaceRoomItemView({ spaceRoom: room, showUnreadIndicator: false,
        hideAvatars: room.state === 'INVITED' && this.vm.info.hideInvitesAvatar,
        uiOnClick: () => this.open(room), trailingAction: () => {
          this.selection(room)
        } })
    } else if (room.state === 'INVITED') {
      ElementSpaceRoomItemView({ spaceRoom: room, showUnreadIndicator: !this.vm.info.seenInvites?.includes(String(room.roomId)),
        hideAvatars: this.vm.info.hideInvitesAvatar, uiOnClick: () => this.open(room), bottomAction: () => {
          this.invite(room)
        } })
    } else if (!room.state || room.state === 'LEFT') {
      ElementSpaceRoomItemView({ spaceRoom: room, uiOnClick: () => this.open(room), trailingAction: () => {
        this.join(room)
      } })
    } else {
      ElementSpaceRoomItemView({ spaceRoom: room, uiOnClick: () => this.open(room) })
    }
  }

  @Builder
  listContent() {
    List() {
      if (!this.vm.managing) {
        ListItem() {
          Column() {
            ElementSpaceHeaderView({ name: this.vm.info.name, alias: this.vm.info.alias, topic: this.vm.info.topic,
              avatarData: { id: this.vm.info.roomId ?? '', name: this.vm.info.name, size: 64, url: this.vm.info.avatarUrl },
              heroes: this.vm.info.heroes ?? [], numberOfMembers: this.vm.info.members ?? 1,
              uiVisibility: this.str(this.vm.info.isPublic ? $r('app.string.common_public_space') : $r('app.string.common_private_space')),
              topicMaxLines: 2, onTopicClick: () => { this.topic = true } })
            ElementHorizontalDivider()
          }.width('100%')
        }.transition(TransitionEffect.OPACITY.combine(TransitionEffect.scale({ y: 0 })))
      }
      if (this.vm.visible().length === 0 && this.vm.info.canEdit && !this.vm.loading) {
        ListItem() {
          Column() {
            ElementIconTitleSubtitleMolecule({ title: this.str($r('app.string.screen_space_empty_state_title')),
              iconStyle: $r('app.media.ic_compound_room') }).padding({ left: 24, right: 24, top: 40, bottom: 24 })
            ElementButtonColumnMolecule({ content: this.buttons }).padding({ left: 16, right: 16 })
          }.width('100%').padding({ bottom: 24 })
        }
      } else {
        ForEach(this.vm.visible(), (room: SpaceRoom, index: number) => {
          ListItem() {
            Column() {
              this.roomRow(room)
              if (index < this.vm.visible().length - 1) {
                ElementHorizontalDivider()
              }
            }.width('100%')
          }
        }, (room: SpaceRoom, index: number) => JSON.stringify(room) + index + String(this.vm.managing) +
          String(this.vm.selected.includes(String(room.roomId))) + String(this.vm.joining.includes(String(room.roomId))))
        if (this.vm.loading) {
          ListItem() {
            Row() {
              LoadingProgress().width(40).height(40).color($r('app.color.compound_bg_action_primary_rest'))
            }.justifyContent(FlexAlign.Center).width('100%').padding({ top: 8, bottom: 8 })
          }
        }
      }
    }.layoutWeight(1).width('100%').scrollBar(BarState.Off)
  }

  @Builder
  dialogs() {
    if (this.vm.confirm) {
      ElementConfirmationDialog({
        title: this.getUIContext().getHostContext()?.resourceManager.getPluralStringValueSync(
          $r('app.plural.screen_space_remove_rooms_confirmation_title').id, this.vm.selected.length)
          .replace('%1$d', String(this.vm.selected.length)).replace('%2$s', this.vm.info.name ?? this.vm.info.roomId ?? ''),
        content: this.str($r('app.string.screen_space_remove_rooms_confirmation_content')),
        submitText: this.str($r('app.string.action_remove')), destructiveSubmit: true,
        icon: () => { this.icon($r('app.media.ic_compound_error'), true) },
        onDismiss: () => { this.vm.confirm = false }, onSubmitClick: () => this.vm.remove() })
    } else if (this.vm.decline) {
      ElementConfirmationDialog({ title: this.str($r('app.string.screen_invites_decline_chat_title')),
        content: this.str($r('app.string.screen_invites_decline_chat_message')).replace('%1$s', this.vm.decline.displayName),
        submitText: this.str($r('app.string.action_decline')), destructiveSubmit: true,
        onDismiss: () => { this.vm.decline = undefined }, onSubmitClick: () => this.vm.declineInvite() })
    } else if (this.leave) {
      ElementConfirmationDialog({ title: this.str($r('app.string.screen_leave_space_title')).replace('%1$s',
        this.vm.info.name ?? this.vm.info.roomId ?? ''), submitText: this.str($r('app.string.action_leave_space')),
        destructiveSubmit: true, onDismiss: () => { this.leave = false }, onSubmitClick: () => {
          // TODO(data-layer) Complete the leave-space flow before returning.
          this.leave = false
          this.pathStack.pop()
        } })
    }
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.Center }) {
        Column() {
          this.bar()
          this.listContent()
        }.width('100%').height('100%')
        ElementAsyncIndicatorHost({ state: this.vm.failed ? 'Failure' : undefined })
        this.dialogs()
      }.width('100%').height('100%')
      .bindSheet(this.topic, this.description, { backgroundColor: elementTheme.canvas(), height: SheetSize.FIT_CONTENT, showClose: false,
        onDisappear: () => { this.topic = false } })
    }.hideTitleBar(true).backgroundColor(elementTheme.canvas())
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
      this.vm.load((ctx.pathInfo.param as SpaceParams) ?? {})
    })
    .onBackPressed(() => {
      if (this.vm.confirm) this.vm.confirm = false
      else if (this.vm.decline) this.vm.decline = undefined
      else if (this.leave) this.leave = false
      else if (this.vm.managing) this.vm.manage(false)
      else return false
      return true
    })
  }
}
