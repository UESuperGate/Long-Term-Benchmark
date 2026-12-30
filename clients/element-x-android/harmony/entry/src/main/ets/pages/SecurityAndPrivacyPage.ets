import { ElementTopAppBar } from '../components/TopAppBar/TopAppBar'
import { ElementBackButton } from '../components/BackButton/BackButton'
import { ElementButton } from '../components/Button/Button'
import { elementTheme } from '../components/ElementTheme'
import { tintFilter } from '../components/IconTint'
import { SecurityAndPrivacyPageViewModel } from './viewmodel/SecurityAndPrivacyPageViewModel'
import { SecurityAndPrivacyParams, SecurityRoomAccess, SecurityHistory } from './model/SecurityAndPrivacyPage/SecurityPrivacyModels'
import { ElementConfirmationDialog } from '../components/ConfirmationDialog/ConfirmationDialog'
import { ElementSaveChangesDialog } from './components/SaveChangesDialog/SaveChangesDialog'
import { ElementProgressDialog } from './components/ProgressDialog/ProgressDialog'
import { ElementAsyncActionErrorDialog } from './components/ErrorDialog8/ErrorDialog8'

@Builder
export function SecurityAndPrivacyPageBuilder() { SecurityAndPrivacyPage() }

@ComponentV2
export struct SecurityAndPrivacyPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: SecurityAndPrivacyPageViewModel = new SecurityAndPrivacyPageViewModel()

  @Monitor('vm.saveState')
  private saveFinished(): void {
    if (this.vm.saveState === 'success') this.pathStack.pop()
  }

  private str(id: Resource): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(id.id) ?? ''
  }

  private formatted(id: Resource, value: string): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(id.id, value) ?? ''
  }

  private back(): boolean {
    if (this.vm.backShouldPop()) this.pathStack.pop()
    return true
  }

  private accessTitle(access: SecurityRoomAccess): Resource {
    if (access === 'anyone') return $r('app.string.screen_security_and_privacy_room_access_anyone_option_title')
    if (access === 'spaceMember') return $r('app.string.screen_security_and_privacy_room_access_space_members_option_title')
    if (access === 'askToJoin' || access === 'askToJoinSpaceMember')
      return $r('app.string.screen_security_and_privacy_ask_to_join_option_title')
    return $r('app.string.screen_security_and_privacy_room_access_invite_only_option_title')
  }

  private accessDescription(access: SecurityRoomAccess): string {
    if (access === 'anyone') return this.str($r('app.string.screen_security_and_privacy_room_access_anyone_option_description'))
    if (access === 'askToJoin') return this.str($r('app.string.screen_security_and_privacy_ask_to_join_option_description'))
    if (access === 'inviteOnly') return this.str($r('app.string.screen_security_and_privacy_room_access_invite_only_option_description'))
    if (access === 'spaceMember') {
      if (this.vm.selectionMode === 'none')
        return this.str($r('app.string.screen_security_and_privacy_room_access_space_members_option_unavailable_description'))
      if (this.vm.selectionMode === 'single') return this.formatted(
        $r('app.string.screen_security_and_privacy_room_access_space_members_option_single_parent_description'),
        this.vm.singleSpaceName || this.vm.singleSpaceId)
      return this.str($r('app.string.screen_security_and_privacy_room_access_space_members_option_multiple_parents_description'))
    }
    if (this.vm.selectionMode === 'single') return this.formatted(
      $r('app.string.screen_security_and_privacy_ask_to_join_single_space_members_option_description'),
      this.vm.singleSpaceName || this.vm.singleSpaceId)
    if (this.vm.selectionMode === 'multiple') return this.str(
      $r('app.string.screen_security_and_privacy_ask_to_join_multiple_spaces_members_option_description'))
    return this.str($r('app.string.screen_security_and_privacy_ask_to_join_option_description'))
  }

  private accessIcon(access: SecurityRoomAccess): Resource {
    if (access === 'anyone') return $r('app.media.ic_compound_public')
    if (access === 'spaceMember') return $r('app.media.ic_compound_space')
    if (access === 'askToJoin' || access === 'askToJoinSpaceMember') return $r('app.media.ic_compound_user_add')
    return $r('app.media.ic_compound_lock')
  }

  private selectAccess(access: SecurityRoomAccess): void {
    if (access === 'spaceMember' || access === 'askToJoinSpaceMember') {
      if (this.vm.selectionMode === 'single') this.vm.changeAccess(access)
      // UNWIRED: SecurityAndPrivacyPresenter.kt:282 — multiple spaces require ManageAuthorizedSpaces, outside migration.
      return
    }
    this.vm.changeAccess(access)
  }

  @Builder
  private backButton() { ElementBackButton({ uiOnClick: () => this.back() }) }

  @Builder
  private saveButton() {
    ElementButton({ text: $r('app.string.action_save'), variant: 'Text',
      uiEnabled: this.vm.canSave(), uiOnClick: () => this.vm.save() })
  }

  @Builder
  private sectionTitle(label: Resource) {
    Text(label).fontSize(17).fontWeight(FontWeight.Medium)
      .fontColor($r('app.color.compound_text_primary'))
      .padding({ left: 16, right: 16 })
  }

  @Builder
  private accessRow(access: SecurityRoomAccess) {
    Row({ space: 16 }) {
      Image(this.accessIcon(access)).width(24).height(24).supportSvg2(true)
        .colorFilter(tintFilter($r('app.color.compound_icon_primary')))
      Column({ space: 4 }) {
        Text(this.accessTitle(access)).fontSize(17).fontColor($r('app.color.compound_text_primary'))
        Text(this.accessDescription(access)).fontSize(14).fontColor($r('app.color.compound_text_secondary'))
      }.alignItems(HorizontalAlign.Start).layoutWeight(1)
      Radio({ value: access, group: 'security-room-access' }).checked(this.vm.edited.roomAccess === access)
        .enabled((access !== 'spaceMember' && access !== 'askToJoinSpaceMember' || this.vm.selectionMode !== 'none') &&
          (access !== 'askToJoin' && access !== 'askToJoinSpaceMember' || this.vm.knockEnabled))
        .hitTestBehavior(HitTestMode.None)
    }.width('100%').constraintSize({ minHeight: 64 })
      .padding({ left: 16, right: 16, top: 8, bottom: 8 })
      .enabled((access !== 'spaceMember' && access !== 'askToJoinSpaceMember' || this.vm.selectionMode !== 'none') &&
        (access !== 'askToJoin' && access !== 'askToJoinSpaceMember' || this.vm.knockEnabled))
      .onClick(() => this.selectAccess(access))
  }

  @Builder
  private accessSection() {
    Column() {
      this.sectionTitle($r('app.string.screen_security_and_privacy_room_access_section_header'))
      this.accessRow('anyone')
      if (this.vm.showSpaceMember()) this.accessRow('spaceMember')
      if (this.vm.showAskToJoin()) this.accessRow('askToJoin')
      if (this.vm.showAskToJoinSpaceMember())
        this.accessRow('askToJoinSpaceMember')
      this.accessRow('inviteOnly')
      if (this.vm.showManageSpaces()) {
        Text(this.formatted($r('app.string.screen_security_and_privacy_room_access_footer'),
          this.str($r('app.string.screen_security_and_privacy_room_access_footer_manage_spaces_action'))))
          .fontSize(14).fontColor($r('app.color.compound_text_secondary'))
          .padding({ left: 56, right: 24, bottom: 12 })
          // UNWIRED: SecurityAndPrivacyPresenter.kt:211 — ManageAuthorizedSpaces is outside the migration manifest.
          .onClick(() => {})
      }
    }.width('100%').alignItems(HorizontalAlign.Start).margin({ top: 24 })
  }

  @Builder
  private visibilitySection() {
    Column() {
      this.sectionTitle($r('app.string.screen_security_and_privacy_room_visibility_section_header'))
      Text(this.formatted($r('app.string.screen_security_and_privacy_room_visibility_section_footer'),
        this.vm.homeserverName)).fontSize(14).fontColor($r('app.color.compound_text_secondary'))
        .padding({ left: 16, right: 16, top: 12 })
    }.width('100%').alignItems(HorizontalAlign.Start)
  }

  @Builder
  private addressSection() {
    Column() {
      this.sectionTitle($r('app.string.screen_security_and_privacy_room_address_section_header'))
      Row({ space: 16 }) {
        Column({ space: 4 }) {
          Text(this.vm.edited.address ||
            this.str($r('app.string.screen_security_and_privacy_add_room_address_action')))
            .fontSize(17).fontColor($r('app.color.compound_text_primary'))
          Text($r('app.string.screen_security_and_privacy_room_address_section_footer'))
            .fontSize(14).fontColor($r('app.color.compound_text_secondary'))
        }.alignItems(HorizontalAlign.Start).layoutWeight(1)
        if (!this.vm.edited.address) Image($r('app.media.ic_compound_plus')).width(24).height(24).supportSvg2(true)
          .colorFilter(tintFilter($r('app.color.compound_icon_accent_primary')))
      }.width('100%').constraintSize({ minHeight: 56 }).padding({ left: 16, right: 16, top: 8, bottom: 8 })
        // UNWIRED: SecurityAndPrivacyPresenter.kt:182 — EditRoomAddress is outside the migration manifest.
        .onClick(() => {})
      Row({ space: 16 }) {
        Column({ space: 4 }) {
          Text($r('app.string.screen_security_and_privacy_room_directory_visibility_toggle_title'))
            .fontSize(17).fontColor($r('app.color.compound_text_primary'))
          Text(this.formatted($r('app.string.screen_security_and_privacy_room_directory_visibility_toggle_description'),
            this.vm.homeserverName)).fontSize(14).fontColor($r('app.color.compound_text_secondary'))
        }.alignItems(HorizontalAlign.Start).layoutWeight(1)
        if (this.vm.edited.directoryState === 'loading' || this.vm.edited.directoryState === 'uninitialized') {
          LoadingProgress().width(20).height(20)
        } else {
          Toggle({ type: ToggleType.Switch, isOn: this.vm.edited.visibleInDirectory })
            .enabled(this.vm.edited.directoryState === 'success').hitTestBehavior(HitTestMode.None)
        }
      }.width('100%').constraintSize({ minHeight: 56 }).padding({ left: 16, right: 16, top: 8, bottom: 8 })
        .onClick(() => this.vm.toggleDirectory())
    }.width('100%').alignItems(HorizontalAlign.Start)
  }

  @Builder
  private encryptionSection() {
    Column() {
      this.sectionTitle($r('app.string.screen_security_and_privacy_encryption_section_header'))
      Row({ space: 16 }) {
        Column({ space: 4 }) {
          Text($r('app.string.screen_security_and_privacy_encryption_toggle_title'))
            .fontSize(17).fontColor($r('app.color.compound_text_primary'))
          Text($r('app.string.screen_security_and_privacy_encryption_section_footer'))
            .fontSize(14).fontColor($r('app.color.compound_text_secondary'))
        }.alignItems(HorizontalAlign.Start).layoutWeight(1)
        Toggle({ type: ToggleType.Switch, isOn: this.vm.edited.encrypted })
          .enabled(!this.vm.saved.encrypted).hitTestBehavior(HitTestMode.None)
      }.width('100%').constraintSize({ minHeight: 56 }).padding({ left: 16, right: 16, top: 8, bottom: 8 })
        .onClick(() => this.vm.toggleEncryption())
    }.width('100%').alignItems(HorizontalAlign.Start)
  }

  private historyTitle(history: SecurityHistory): Resource {
    if (history === 'invited') return $r('app.string.screen_security_and_privacy_room_history_since_invite_option_title')
    if (history === 'worldReadable') return $r('app.string.screen_security_and_privacy_room_history_anyone_option_title')
    return $r('app.string.screen_security_and_privacy_room_history_since_selecting_option_title')
  }

  @Builder
  private historyRow(history: SecurityHistory, enabled: boolean) {
    Row() {
      Text(this.historyTitle(history)).fontSize(17).fontColor($r('app.color.compound_text_primary'))
        .layoutWeight(1)
      Radio({ value: history, group: 'room-history' }).checked(this.vm.edited.history === history)
        .enabled(enabled).hitTestBehavior(HitTestMode.None)
    }.width('100%').constraintSize({ minHeight: 56 }).padding({ left: 16, right: 16 })
      .enabled(enabled).onClick(() => this.vm.changeHistory(history))
  }

  @Builder
  private savedHistoryRow() {
    Row() {
      Text(this.historyTitle(this.vm.saved.history)).fontSize(17)
        .fontColor($r('app.color.compound_text_secondary')).layoutWeight(1)
      Radio({ value: this.vm.saved.history, group: 'room-history' }).checked(true)
        .enabled(false).hitTestBehavior(HitTestMode.None)
    }.width('100%').constraintSize({ minHeight: 56 }).padding({ left: 16, right: 16 })
      .enabled(false)
  }

  @Builder
  private historySection() {
    Column() {
      this.sectionTitle($r('app.string.screen_security_and_privacy_room_history_section_header'))
      Text(this.formatted($r('app.string.screen_security_and_privacy_room_history_section_footer'),
        this.str($r('app.string.action_learn_more'))))
        .fontSize(14).fontColor($r('app.color.compound_text_secondary'))
        .padding({ left: 16, right: 16, top: 8 })
        // UNWIRED: SecurityAndPrivacyView.kt:400 — external history help URL requires browser integration.
        .onClick(() => {})
      ForEach(this.vm.historyOptions(), (history: SecurityHistory) => { this.historyRow(history, true) },
        (history: SecurityHistory) => history + ':' + this.vm.edited.history)
      if (!this.vm.historyOptions().includes(this.vm.saved.history)) this.savedHistoryRow()
    }.width('100%').alignItems(HorizontalAlign.Start)
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        Column() {
          ElementTopAppBar({ titleStr: this.str($r('app.string.screen_security_and_privacy_title')),
            navigationIcon: () => { this.backButton() }, actions: () => { this.saveButton() } })
          Scroll() {
            Column({ space: 32 }) {
              if (this.vm.permissions.canChangeRoomAccess) this.accessSection()
              if (this.vm.showRoomVisibility()) {
                this.visibilitySection()
                this.addressSection()
              }
              if (this.vm.showEncryption()) this.encryptionSection()
              if (this.vm.showHistory()) this.historySection()
            }.width('100%').alignItems(HorizontalAlign.Start)
          }.width('100%').layoutWeight(1).align(Alignment.TopStart)
        }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
        if (this.vm.encryptionConfirmation) {
          ElementConfirmationDialog({ title: this.str($r('app.string.screen_security_and_privacy_enable_encryption_alert_title')),
            content: this.str($r('app.string.screen_security_and_privacy_enable_encryption_alert_description')),
            submitText: this.str($r('app.string.screen_security_and_privacy_enable_encryption_alert_confirm_button_title')),
            onSubmitClick: () => this.vm.confirmEncryption(), onDismiss: () => this.vm.cancelEncryption() })
        }
        if (this.vm.saveState === 'confirming') {
          ElementSaveChangesDialog({ onSaveClick: () => this.vm.save(),
            onDiscardClick: () => { this.vm.dismissExit(); this.pathStack.pop() },
            onDismiss: () => this.vm.dismissExit() })
        } else if (this.vm.saveState === 'loading') {
          ElementProgressDialog({ text: this.str($r('app.string.common_saving')) })
        } else if (this.vm.saveState === 'failure') {
          ElementAsyncActionErrorDialog({ content: this.str($r('app.string.error_unknown')),
            onErrorDismiss: () => this.vm.dismissSaveError() })
        }
      }.width('100%').height('100%')
    }.hideTitleBar(true).backgroundColor(elementTheme.canvas())
      .onBackPressed(() => this.back())
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack
        this.vm.load(ctx.pathInfo.param as SecurityAndPrivacyParams)
      })
  }
}
