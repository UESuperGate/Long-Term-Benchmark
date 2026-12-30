import { RouteArgs } from './model/RouteArgs'
import { elementTheme } from '../components/ElementTheme'
import { tintFilter } from '../components/IconTint'
import { AvatarData } from '../components/Avatar/AvatarModels'
import { MatrixUser } from '../components/SelectedUsersRowList/SelectedUsersRowListModels'
import { ElementAvatarPickerView } from '../components/AvatarPickerView/AvatarPickerView'
import { ElementTopAppBar } from '../components/TopAppBar/TopAppBar'
import { ElementBackButton } from '../components/BackButton/BackButton'
import { ElementButton } from '../components/Button/Button'
import { ElementTextField } from '../components/TextField/TextField'
import { ElementListItem } from '../components/ListItem/ListItem'
import { ElementHorizontalDivider } from '../components/HorizontalDivider/HorizontalDivider'
import { ElementProgressDialog } from '../components/ProgressDialog/ProgressDialog'
import { ElementRetryDialog } from '../components/RetryDialog/RetryDialog'
import { ElementCheckableUserRow } from '../components/CheckableUserRow/CheckableUserRow'
import { ElementSelectedUsersRowList } from '../components/SelectedUsersRowList/SelectedUsersRowList'
import { ElementConfirmationDialog } from '../components/ConfirmationDialog/ConfirmationDialog'
import { ElementPermissionSettingsDialog } from './components/ConfirmationDialog5/ConfirmationDialog5'
import { AvatarActionBottomSheet, AvatarActionType } from './components/AvatarActionBottomSheet/AvatarActionBottomSheet'
import { CreateSpacePageViewModel } from './viewmodel/CreateSpacePageViewModel'

@Builder
export function CreateSpacePageBuilder() {
  CreateSpacePage()
}

@ComponentV2
export struct CreateSpacePage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: CreateSpacePageViewModel = new CreateSpacePageViewModel()
  @Local showAvatar: boolean = false
  @Local permissionDenied: boolean = false

  private label(res: Resource): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(res.id) ?? ''
  }

  private finish(): void {
    this.pathStack.pushPathByName('LoadingRoomPage', { roomId: this.vm.roomId, isSpace: true } as RouteArgs)
  }

  private submit(): void {
    this.getUIContext().getFocusController().clearFocus()
    this.vm.submit(() => this.finish())
  }

  private pick(): void {
    if (this.showAvatar) {
      return
    }
    this.getUIContext().getFocusController().clearFocus()
    // OVERLAY: AvatarActionBottomSheet
    this.showAvatar = true
  }

  private avatar(): AvatarData {
    return { id: '#', url: this.vm.avatarUri, size: 64 }
  }

  @Builder
  backIcon() {
    ElementBackButton({ uiOnClick: () => { this.pathStack.pop() } })
  }

  @Builder
  createAction() {
    ElementButton({ text: $r('app.string.action_create'), variant: 'Text',
      uiEnabled: this.vm.valid(), uiOnClick: () => this.submit() })
  }

  @Builder
  skipAction() {
    ElementButton({ text: $r('app.string.action_skip'), variant: 'Text', uiOnClick: () => this.finish() })
  }

  @Builder
  section(title: Resource) {
    Column() {
      ElementHorizontalDivider()
      Text(title).fontSize(16).fontWeight(FontWeight.Medium).fontColor($r('app.color.compound_text_primary')).padding(16)
    }.width('100%').alignItems(HorizontalAlign.Start).padding({ top: 16 })
  }

  @Builder
  accessContent(publicAccess: boolean) {
    Row({ space: 16 }) {
      Image(publicAccess ? $r('app.media.ic_compound_public') : $r('app.media.ic_compound_lock'))
        .width(24).height(24).supportSvg2(true).colorFilter(tintFilter(this.vm.isPublic === publicAccess ?
        $r('app.color.compound_icon_primary') : $r('app.color.compound_icon_secondary')))
      Column({ space: 4 }) {
        Text(publicAccess ? $r('app.string.screen_create_room_room_access_section_public_option_title') :
          $r('app.string.screen_create_room_room_access_section_private_option_title'))
          .fontSize(16).fontColor($r('app.color.compound_text_primary'))
        Text(publicAccess ? $r('app.string.screen_create_room_room_access_section_public_option_description') :
          $r('app.string.screen_create_room_room_access_section_private_option_description'))
          .fontSize(14).fontColor($r('app.color.compound_text_secondary'))
      }.alignItems(HorizontalAlign.Start).layoutWeight(1)
      Radio({ group: 'spaceAccess', value: publicAccess ? 'public' : 'private' })
        .checked(this.vm.isPublic === publicAccess).hitTestBehavior(HitTestMode.None)
    }.width('100%')
  }

  @Builder
  access(publicAccess: boolean) {
    ElementListItem({ content: () => { this.accessContent(publicAccess) }, uiOnClick: () => {
      this.getUIContext().getFocusController().clearFocus()
      this.vm.selectAccess(publicAccess)
    } })
  }

  @Builder
  prefix() {
    Text('#').fontSize(16).fontWeight(FontWeight.Medium).fontColor($r('app.color.compound_text_secondary'))
  }

  @Builder
  suffix() {
    Text(this.vm.server).fontSize(16).fontWeight(FontWeight.Medium).fontColor($r('app.color.compound_text_secondary'))
  }

  @Builder
  configure() {
    ElementTopAppBar({ titleStr: this.label($r('app.string.screen_create_room_new_space_title')),
      navigationIcon: () => { this.backIcon() }, actions: () => { this.createAction() } })
    Scroll() {
      Column() {
        Row({ space: 24 }) {
          Stack() {
            if (this.vm.avatarUri) {
              ElementAvatarPickerView({ state: this.avatar(), uiOnClick: () => this.pick() })
                .scale({ x: 0.8, y: 0.8 })
            } else {
              Image($r('app.media.ic_compound_take_photo')).width(48).height(48).padding(12)
                .supportSvg2(true).colorFilter(tintFilter($r('app.color.compound_icon_primary')))
                .backgroundColor($r('app.color.compound_bg_subtle_secondary')).borderRadius(24)
                .accessibilityText($r('app.string.a11y_edit_avatar'))
                .accessibilityDescription($r('app.string.a11y_edit_avatar')).onClick(() => this.pick())
            }
          }.width(64).height(64)
          Column() {
            ElementTextField({ value: this.vm.name, singleLine: true,
              label: this.label($r('app.string.common_name')),
              placeholder: this.label($r('app.string.screen_create_room_name_placeholder')),
              onValueChange: (value: string) => this.vm.changeName(value) })
          }.layoutWeight(1).padding({ bottom: 18 })
        }.width('100%').padding({ left: 16, right: 16 })
        Column() {
          ElementTextField({ value: this.vm.topic, maxLines: 3,
            label: this.label($r('app.string.screen_create_room_topic_label')),
            placeholder: this.label($r('app.string.screen_create_room_topic_placeholder')),
            onValueChange: (value: string) => { this.vm.topic = value } })
        }.width('100%').padding(16)
        this.section($r('app.string.screen_create_room_room_access_section_title'))
        this.access(true)
        this.access(false)
        if (this.vm.isPublic) {
          this.section($r('app.string.screen_create_room_room_address_section_title'))
          Column() {
            ElementTextField({ value: this.vm.address, singleLine: true, leadingIcon: () => { this.prefix() }, trailingIcon: () => { this.suffix() },
              supportingText: this.label(this.vm.addressError() ?? $r('app.string.screen_create_room_room_address_section_footer')),
              validity: this.vm.addressError() ? 'Error' : 'None',
              onValueChange: (value: string) => this.vm.changeAddress(value) })
          }.width('100%').padding({ left: 16, right: 16 })
        }
      }.width('100%').alignItems(HorizontalAlign.Start)
    }.align(Alignment.TopStart).layoutWeight(1).width('100%')
  }

  @Builder
  invite() {
    ElementTopAppBar({ titleStr: this.label($r('app.string.screen_create_room_add_people_title')), actions: () => { this.skipAction() } })
    Search({ value: this.vm.query, placeholder: this.label($r('app.string.action_search')) })
      .onChange((q: string) => { this.vm.query = q })
    if (this.vm.selected.length) {
      ElementSelectedUsersRowList({ selectedUsers: this.vm.selected, autoScroll: true,
        onUserRemove: (user: MatrixUser) => this.vm.toggle(user, false), contentPadding: { top: 16, bottom: 16 } })
    }
    List() {
      ForEach(this.vm.results(), (user: MatrixUser) => {
        ListItem() {
          ElementCheckableUserRow({ data: user, checked: this.vm.checked(user),
            onCheckedChange: (checked: boolean) => this.vm.toggle(user, checked) })
        }
      }, (user: MatrixUser) => JSON.stringify(user))
      if (this.vm.query.trim() && !this.vm.results().length) {
        ListItem() {
          Text($r('app.string.common_no_results')).fontColor($r('app.color.compound_text_secondary')).padding(16)
        }
      }
    }.layoutWeight(1).width('100%')
    ElementButton({ text: $r('app.string.action_finish'), fullWidth: true,
      uiEnabled: !this.vm.pending, uiOnClick: () => this.submit() }).margin({ bottom: 16 })
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        Column() {
          if (this.vm.inviting) {
            this.invite()
          } else {
            this.configure()
          }
        }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
        if (this.vm.pending) {
          ElementProgressDialog({ text: this.label(this.vm.inviting ?
            $r('app.string.screen_room_details_invite_people_preparing') : $r('app.string.common_creating_space')) })
        } else if (this.vm.failed) {
          ElementRetryDialog({ content: this.label(this.vm.inviting ?
            $r('app.string.error_unknown') : $r('app.string.screen_create_room_error_creating_space')),
            onDismiss: () => this.vm.cancel(), onRetry: () => this.submit() })
        } else if (this.permissionDenied) {
          ElementPermissionSettingsDialog({ permission: 'camera',
            onDismiss: () => { this.permissionDenied = false },
            onOpenSystemSettings: () => {
              this.permissionDenied = false
              // TODO(data-layer) Open application permission settings via the camera permission presenter.
            } })
        }
        if (this.showAvatar) {
          AvatarActionBottomSheet({ actions: this.vm.avatarUri ? ['takePhoto', 'choosePhoto', 'remove'] : ['takePhoto', 'choosePhoto'],
            onSelectAction: (action: AvatarActionType) => {
              if (action === 'remove') this.vm.avatarUri = ''
            }, onDismiss: () => { this.showAvatar = false } })
        }
      }.width('100%').height('100%')
        .background(elementTheme.canvas(), { ignoresLayoutSafeAreaEdges: [LayoutSafeAreaEdge.TOP, LayoutSafeAreaEdge.BOTTOM] })
    }
    .hideTitleBar(true)
    .backgroundColor(elementTheme.canvas())
    .onReady((ctx: NavDestinationContext) => { this.pathStack = ctx.pathStack })
    .onBackPressed(() => {
      this.vm.cancel()
      this.permissionDenied = false
      return false
    })
    .onDisAppear(() => this.vm.cancel())
  }
}
