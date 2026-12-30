import { AvatarData } from '../components/Avatar/AvatarModels'
import { ElementTopAppBar } from '../components/TopAppBar/TopAppBar'
import { ElementBackButton } from '../components/BackButton/BackButton'
import { ElementTextField } from '../components/TextField/TextField'
import { ElementAvatarPickerView } from '../components/AvatarPickerView/AvatarPickerView'
import { ElementButton } from '../components/Button/Button'
import { elementTheme } from '../components/ElementTheme'
import { tintFilter } from '../components/IconTint'
import { ConfigureRoomPageViewModel } from './viewmodel/ConfigureRoomPageViewModel'
import { ConfigureRoomParams, ConfigureParentSpace, RoomJoinRule } from './model/ConfigureRoomPage/ConfigureRoomModels'
import { AvatarActionBottomSheet, AvatarActionType } from './components/AvatarActionBottomSheet/AvatarActionBottomSheet'
import { ElementProgressDialog } from './components/ProgressDialog/ProgressDialog'
import { RetryDialog } from './components/RetryDialog/RetryDialog'
import { ElementModalBottomSheetContent } from './components/ModalBottomSheet/ModalBottomSheet'

@Builder
export function ConfigureRoomPageBuilder() { ConfigureRoomPage() }

@ComponentV2
export struct ConfigureRoomPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: ConfigureRoomPageViewModel = new ConfigureRoomPageViewModel()
  @Local avatarSheetOpen: boolean = false
  @Local parentSheetOpen: boolean = false

  @Monitor('vm.createdRoomId')
  private roomCreated(): void {
    if (this.vm.createdRoomId) {
      this.pathStack.replacePathByName('AddPeoplePage', { roomId: this.vm.createdRoomId })
    }
  }

  private str(id: Resource): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(id.id) ?? ''
  }

  private formatted(id: Resource, value: string): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(id.id, value) ?? ''
  }

  private title(): Resource {
    return this.vm.isSpace ? $r('app.string.screen_create_room_new_space_title') :
      $r('app.string.screen_create_room_new_room_title')
  }

  private ruleTitle(rule: RoomJoinRule): Resource {
    if (rule === 'public') return $r('app.string.screen_create_room_room_access_section_public_option_title')
    if (rule === 'knock') return $r('app.string.screen_create_room_room_access_section_knocking_option_title')
    if (rule === 'restricted') return $r('app.string.screen_create_room_room_access_section_restricted_option_title')
    if (rule === 'knockRestricted') return $r('app.string.screen_create_room_room_access_section_knocking_restricted_option_title')
    return $r('app.string.screen_create_room_room_access_section_private_option_title')
  }

  private ruleDescription(rule: RoomJoinRule): string {
    if (rule === 'public') return this.str($r('app.string.screen_create_room_room_access_section_public_option_description'))
    if (rule === 'knock') return this.str($r('app.string.screen_create_room_room_access_section_knocking_option_description'))
    if (rule === 'restricted') return this.formatted(
      $r('app.string.screen_create_room_room_access_section_restricted_option_description'),
      this.vm.selectedSpace()?.displayName ?? '')
    if (rule === 'knockRestricted') return this.formatted(
      $r('app.string.screen_create_room_room_access_section_knocking_restricted_option_description'),
      this.vm.selectedSpace()?.displayName ?? '')
    return this.str($r('app.string.screen_create_room_room_access_section_private_option_description'))
  }

  private ruleIcon(rule: RoomJoinRule): Resource {
    if (rule === 'public') return $r('app.media.ic_compound_public')
    if (rule === 'restricted') return $r('app.media.ic_compound_space')
    if (rule === 'knock' || rule === 'knockRestricted') return $r('app.media.ic_compound_user_add')
    return $r('app.media.ic_compound_lock')
  }

  @Builder
  private backButton() {
    ElementBackButton({ uiOnClick: () => this.pathStack.pop() })
  }

  @Builder
  private createAction() {
    ElementButton({ text: $r('app.string.action_create'), variant: 'Text',
      uiEnabled: this.vm.isValid(), uiOnClick: () => this.vm.create() })
  }

  @Builder
  private sectionTitle(label: Resource, divider: boolean) {
    Column() {
      if (divider) Divider().width('100%')
      Text(label).fontSize(14).fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.compound_text_secondary'))
        .padding({ left: 16, right: 16, top: 16, bottom: 8 })
    }.width('100%').alignItems(HorizontalAlign.Start)
  }

  @Builder
  private roomName() {
    Row({ space: 16 }) {
      ElementAvatarPickerView({ state: { id: '#', name: this.vm.roomName,
        url: this.vm.avatarUri || undefined, size: 80 } as AvatarData,
        uiOnClick: () => { this.avatarSheetOpen = true } })
      ElementTextField({ label: this.str($r('app.string.common_name')),
        value: this.vm.roomName, placeholder: this.str($r('app.string.screen_create_room_name_placeholder')),
        singleLine: true, onValueChange: (value: string) => this.vm.setRoomName(value) })
        .layoutWeight(1).margin({ bottom: 18 })
    }.width('100%').alignItems(VerticalAlign.Center).padding({ left: 16, right: 16 })
  }

  @Builder
  private topic() {
    ElementTextField({ label: this.str($r('app.string.screen_create_room_topic_label')),
      value: this.vm.topic, placeholder: this.str($r('app.string.screen_create_room_topic_placeholder')),
      maxLines: 3, onValueChange: (value: string) => this.vm.setTopic(value) })
      .width('100%').padding({ left: 16, right: 16 })
  }

  @Builder
  private parentSpace() {
    if (!this.vm.isSpace && this.vm.spaces.length > 0) {
      this.sectionTitle($r('app.string.common_space'), false)
      Row() {
        Column({ space: 4 }) {
          Text(this.vm.selectedSpace()?.displayName ??
            this.str($r('app.string.screen_create_room_space_selection_no_space_title')))
            .fontSize(17).fontColor($r('app.color.compound_text_primary')).maxLines(1)
          if (this.vm.selectedSpace()?.canonicalAlias) {
            Text(this.vm.selectedSpace()!.canonicalAlias!)
              .fontSize(14).fontColor($r('app.color.compound_text_secondary')).maxLines(1)
          }
        }.alignItems(HorizontalAlign.Start)
      }.width('100%').constraintSize({ minHeight: 56 }).padding({ left: 16, right: 16, top: 8, bottom: 8 })
        .onClick(() => { this.parentSheetOpen = true })
    }
  }

  @Builder
  private ruleRow(rule: RoomJoinRule) {
    Row({ space: 16 }) {
      Image(this.ruleIcon(rule)).width(40).height(40).padding(8).supportSvg2(true)
        .colorFilter(tintFilter(this.vm.joinRule === rule ?
          $r('app.color.compound_icon_primary') : $r('app.color.compound_icon_secondary')))
      Column({ space: 4 }) {
        Text(this.ruleTitle(rule)).fontSize(17).fontColor($r('app.color.compound_text_primary'))
        Text(this.ruleDescription(rule)).fontSize(14).fontColor($r('app.color.compound_text_secondary'))
      }.alignItems(HorizontalAlign.Start).layoutWeight(1)
      Radio({ value: rule, group: 'room-join-rule' }).checked(this.vm.joinRule === rule)
        .hitTestBehavior(HitTestMode.None)
    }.width('100%').constraintSize({ minHeight: 64 })
      .padding({ left: 16, right: 16, top: 8, bottom: 8 })
      .onClick(() => this.vm.selectRule(rule))
  }

  @Builder
  private addressLeading() {
    Text('#').fontSize(17).fontColor($r('app.color.compound_text_secondary'))
  }

  @Builder
  private addressTrailing() {
    Text(this.vm.homeserverName).fontSize(17).fontColor($r('app.color.compound_text_secondary'))
  }

  @Builder
  private addressField() {
    if (this.vm.joinRule === 'public' || this.vm.joinRule === 'knock') {
      this.sectionTitle($r('app.string.screen_create_room_room_address_section_title'), true)
      ElementTextField({ value: this.vm.address, singleLine: true,
        supportingText: this.vm.addressValidity === 'invalid' ?
          this.str($r('app.string.error_room_address_invalid_symbols')) :
          this.vm.addressValidity === 'notAvailable' ?
            this.str($r('app.string.error_room_address_already_exists')) :
            this.str($r('app.string.screen_create_room_room_address_section_footer')),
        validity: this.vm.addressValidity === 'invalid' || this.vm.addressValidity === 'notAvailable' ? 'Error' : 'None',
        leadingIcon: () => { this.addressLeading() }, trailingIcon: () => { this.addressTrailing() },
        onValueChange: (value: string) => this.vm.setAddress(value) })
        .width('100%').padding({ left: 16, right: 16 })
    }
  }

  @Builder
  private parentChoices() {
    Text($r('app.string.common_space')).fontSize(18).fontWeight(FontWeight.Medium).padding(16)
    Text($r('app.string.screen_create_room_space_selection_no_space_option')).width('100%').padding(16)
      .onClick(() => { this.vm.selectParentSpace(''); this.parentSheetOpen = false })
    ForEach(this.vm.spaces, (space: ConfigureParentSpace) => {
      Text(space.displayName).width('100%').padding(16)
        .onClick(() => { this.vm.selectParentSpace(space.roomId); this.parentSheetOpen = false })
    }, (space: ConfigureParentSpace) => space.roomId + ':' + space.displayName)
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        Column() {
          ElementTopAppBar({ titleStr: this.str(this.title()),
            navigationIcon: () => { this.backButton() }, actions: () => { this.createAction() } })
          Scroll() {
            Column() {
              this.roomName()
              Blank().height(16)
              this.topic()
              Blank().height(16)
              this.parentSpace()
              this.sectionTitle($r('app.string.screen_create_room_room_access_section_title'), true)
              ForEach(this.vm.availableRules(), (rule: RoomJoinRule) => { this.ruleRow(rule) },
                (rule: RoomJoinRule) => rule + ':' + this.vm.joinRule + ':' + this.vm.parentSpaceId)
              this.addressField()
            }.width('100%').alignItems(HorizontalAlign.Start)
          }.width('100%').layoutWeight(1).align(Alignment.TopStart)
        }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
        if (this.avatarSheetOpen) {
          AvatarActionBottomSheet({ actions: ['takePhoto', 'choosePhoto', 'remove'],
            onSelectAction: (action: AvatarActionType) => {
              if (action === 'remove') this.vm.avatarUri = ''
            }, onDismiss: () => { this.avatarSheetOpen = false } })
        }
        if (this.parentSheetOpen) {
          Stack({ alignContent: Alignment.Bottom }) {
            Row().width('100%').height('100%').backgroundColor($r('app.color.mtrl_scrim_color'))
              .onClick(() => { this.parentSheetOpen = false })
            ElementModalBottomSheetContent({ content: (): void => this.parentChoices() })
          }.width('100%').height('100%').hitTestBehavior(HitTestMode.Block)
        }
        if (this.vm.createState === 'loading') {
          ElementProgressDialog({ text: this.str($r('app.string.action_create')) })
        } else if (this.vm.createState === 'failure') {
          RetryDialog({ content: this.str($r('app.string.error_unknown')),
            onRetry: () => this.vm.retryCreate(), onDismiss: () => this.vm.cancelCreate() })
        }
      }.width('100%').height('100%')
    }.hideTitleBar(true).backgroundColor(elementTheme.canvas())
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack
        this.vm.load(ctx.pathInfo.param as ConfigureRoomParams)
      })
  }
}
