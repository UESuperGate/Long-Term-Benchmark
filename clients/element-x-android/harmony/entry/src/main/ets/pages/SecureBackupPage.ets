import { common } from '@kit.AbilityKit'
import { systemShare } from '@kit.ShareKit'
import { uniformTypeDescriptor } from '@kit.ArkData'
import { pasteboard } from '@kit.BasicServicesKit'
import { elementTheme } from '../components/ElementTheme'
import { tintFilter } from '../components/IconTint'
import { BackupParams, BackupStep, Recovery, Storage } from './model/SecureBackupPage/Backup'
import { SecureBackupPageViewModel } from './viewmodel/SecureBackupPageViewModel'
import { ElementFlowStepPage } from '../components/FlowStepPage/FlowStepPage'
import { ElementPreferencePage } from '../components/PreferencePage/PreferencePage'
import { ElementListItem } from '../components/ListItem/ListItem'
import { ElementRecoveryKeyView } from '../components/RecoveryKeyView/RecoveryKeyView'
import { ElementErrorDialog } from '../components/ErrorDialog/ErrorDialog'
import { ElementProgressDialog } from '../components/ProgressDialog/ProgressDialog'
import { ElementConfirmationDialog } from '../components/ConfirmationDialog/ConfirmationDialog'
import { ElementVisualList } from '../components/VisualList/VisualList'
import { ElementButton } from '../components/Button/Button'
import { ElementPasswordVisibilityToggle } from '../components/PasswordVisibilityToggle/PasswordVisibilityToggle'
import { ElementHorizontalDivider } from '../components/HorizontalDivider/HorizontalDivider'

@Builder
export function SecureBackupPageBuilder() {
  SecureBackupPage()
}

@ComponentV2
export struct SecureBackupPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: SecureBackupPageViewModel = new SecureBackupPageViewModel()

  private label(res: Resource): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(res.id) ?? ''
  }

  private format(res: Resource): string {
    return this.label(res).replace('%1$s', this.label($r('app.string.app_name')))
  }

  private back(): void {
    this.vm.back(() => { this.pathStack.pop() })
  }

  private learn(): void {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext
    context.openLink('https://element.io/help#encryption5').catch(() => { this.vm.dialog = 'error' })
  }

  private finish(): void {
    this.getUIContext().getPromptAction().showToast({
      message: this.vm.step === BackupStep.Change ? $r('app.string.screen_recovery_key_change_success') :
        $r('app.string.screen_recovery_key_setup_success')
    })
    this.vm.finish(() => { this.pathStack.pop() })
  }

  private async save(share: boolean): Promise<void> {
    if (!this.vm.key) return
    try {
      if (share) {
        const data = new systemShare.SharedData({
          utd: uniformTypeDescriptor.UniformDataType.PLAIN_TEXT, content: this.vm.key.replace(/ /g, '')
        })
        await new systemShare.ShareController(data).show(this.getUIContext().getHostContext() as common.UIAbilityContext, {
          selectionMode: systemShare.SelectionMode.SINGLE, previewMode: systemShare.SharePreviewMode.DEFAULT
        })
      } else {
        await pasteboard.getSystemPasteboard().setData(pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, this.vm.key))
        this.getUIContext().getPromptAction().showToast({ message: $r('app.string.screen_recovery_key_copied_to_clipboard') })
      }
      this.vm.saved = true
    } catch {
      this.vm.dialog = 'error'
    }
  }

  @LocalBuilder
  description() {
    Text() {
      Span(this.label($r('app.string.screen_chat_backup_key_backup_description')).split('%1$s')[0])
      Span($r('app.string.action_learn_more')).fontWeight(FontWeight.Bold).fontColor($r('app.color.compound_text_primary'))
      Span(this.label($r('app.string.screen_chat_backup_key_backup_description')).split('%1$s')[1] ?? '')
    }.fontSize(14).fontColor($r('app.color.compound_text_secondary'))
  }

  @LocalBuilder
  recoveryDescription() {
    Text(this.vm.recovery === Recovery.Disabled ?
      this.format($r('app.string.screen_chat_backup_recovery_action_setup_description')) :
      this.vm.recovery === Recovery.Enabled ? $r('app.string.screen_chat_backup_recovery_action_change_description') :
        $r('app.string.screen_chat_backup_recovery_action_confirm_description'))
      .fontSize(14).fontColor($r('app.color.compound_text_secondary'))
  }

  @LocalBuilder
  preferences() {
    ElementListItem({ uiOnClick: () => this.learn() }) {
      Text($r('app.string.screen_chat_backup_key_backup_title')).fontSize(16).fontColor($r('app.color.compound_text_primary'))
      this.description()
    }
    ElementListItem({ uiOnClick: () => this.vm.toggle() }) {
      Row() {
        Text($r('app.string.screen_chat_backup_key_storage_toggle_title')).fontSize(16)
          .fontColor($r('app.color.compound_text_primary')).layoutWeight(1)
        if (this.vm.storage === Storage.Failed) {
          Text($r('app.string.action_retry')).fontColor($r('app.color.compound_text_primary'))
        } else if (this.vm.storage === Storage.Checking || this.vm.storage === Storage.Disabling) {
          LoadingProgress().width(24).height(24)
        } else {
          Toggle({ type: ToggleType.Switch, isOn: this.vm.storage === Storage.Enabled }).hitTestBehavior(HitTestMode.None)
        }
      }.width('100%')
    }
    ElementHorizontalDivider()
    if (this.vm.recovery !== Recovery.Unknown) {
      ElementListItem({ alwaysClickable: true,
        uiEnabled: this.vm.storage === Storage.Enabled, uiOnClick: () => this.vm.openRecovery() }) {
        Row() {
          Text(this.vm.recovery === Recovery.Disabled ? $r('app.string.screen_chat_backup_recovery_action_setup') :
            this.vm.recovery === Recovery.Enabled ? $r('app.string.screen_chat_backup_recovery_action_change') :
              $r('app.string.screen_chat_backup_recovery_action_confirm'))
            .fontSize(16).fontColor($r('app.color.compound_text_primary')).layoutWeight(1)
          if (this.vm.recovery !== Recovery.Enabled) {
            Circle().width(8).height(8).fill($r('app.color.compound_bg_badge_critical'))
          }
        }.width('100%').opacity(this.vm.storage === Storage.Enabled ? 1 : 0.5)
        this.recoveryDescription()
      }
    }
  }

  @Builder
  warning(point: number) {
    Row({ space: 12 }) {
      Image($r('app.media.ic_compound_close')).width(24).height(24).supportSvg2(true)
        .colorFilter(tintFilter($r('app.color.compound_icon_critical_primary')))
      Text(point === 1 ? $r('app.string.screen_key_backup_disable_description_point_1') :
        this.format($r('app.string.screen_key_backup_disable_description_point_2')))
        .fontSize(16).fontColor($r('app.color.compound_text_secondary')).layoutWeight(1)
    }.width('100%').alignItems(VerticalAlign.Top).padding({ left: 16, right: 16, top: 12, bottom: 12 })
    .backgroundColor($r('app.color.compound_bg_action_secondary_hovered'))
  }

  @LocalBuilder
  body() {
    if (this.vm.step === BackupStep.Disable) {
      Column({ space: 10 }) {
        this.warning(1)
        this.warning(2)
      }.width('100%').padding({ top: 18 })
    } else if (this.vm.step === BackupStep.Reset) {
      Column({ space: 4 }) {
        ElementVisualList({ items: [
          { message: $r('app.string.screen_encryption_reset_bullet_1'), iconVector: $r('app.media.ic_compound_check') }
        ], iconTint: $r('app.color.compound_icon_success_primary') })
        ElementVisualList({ items: [
          { message: $r('app.string.screen_encryption_reset_bullet_2'), iconVector: $r('app.media.ic_compound_info') },
          { message: $r('app.string.screen_encryption_reset_bullet_3'), iconVector: $r('app.media.ic_compound_info') }
        ] })
        Text($r('app.string.screen_encryption_reset_footer')).width('100%').textAlign(TextAlign.Center)
          .fontSize(16).fontWeight(FontWeight.Medium).fontColor($r('app.color.compound_text_action_primary')).margin({ top: 20 })
      }.padding({ top: 8, bottom: 40 })
    } else if (this.vm.step === BackupStep.Password) {
      Column() {
        Row() {
          TextInput({ text: this.vm.input, placeholder: $r('app.string.common_password') })
            .layoutWeight(1).type(this.vm.visible ? InputType.Normal : InputType.Password).showPasswordIcon(false)
            .backgroundColor(Color.Transparent).onChange((v: string) => {
              this.vm.input = v
              this.vm.invalidPassword = false
            })
          ElementPasswordVisibilityToggle({ visible: this.vm.visible, onToggle: () => { this.vm.visible = !this.vm.visible } })
        }.width('100%').backgroundColor($r('app.color.compound_bg_subtle_secondary'))
        .border({ width: this.vm.invalidPassword ? 1 : 0, radius: 10, color: $r('app.color.compound_border_critical_primary') })
        if (this.vm.invalidPassword) {
          Text($r('app.string.screen_reset_encryption_password_error')).fontSize(14).fontColor($r('app.color.compound_text_critical_primary'))
        }
      }.width('100%').alignItems(HorizontalAlign.Start)
    } else {
      Column({ space: 8 }) {
        if (this.vm.key) {
          Column() {
            ElementRecoveryKeyView({ state: this.vm.keyState() })
          }.width('100%').hitTestBehavior(HitTestMode.Block).onClick(() => { this.save(false) })
        } else {
          ElementRecoveryKeyView({ state: this.vm.keyState(), uiOnClick: () => this.vm.generate(),
            onChange: (value: string) => { this.vm.input = value },
            onSubmit: () => this.vm.submit(() => { this.pathStack.pop() }),
            toggleRecoveryKeyVisibility: (value: boolean) => { this.vm.visible = value }
          }).enabled(!this.vm.busy)
        }
        Text(this.vm.step === BackupStep.Enter ? $r('app.string.screen_recovery_key_confirm_key_description') :
          this.vm.key ? $r('app.string.screen_recovery_key_save_key_description') :
            this.vm.step === BackupStep.Change ? $r('app.string.screen_recovery_key_change_generate_key_description') :
              $r('app.string.screen_recovery_key_setup_generate_key_description'))
          .fontSize(14).fontColor($r('app.color.compound_text_secondary'))
      }.width('100%').alignItems(HorizontalAlign.Start).padding({ top: 52, bottom: this.vm.step === BackupStep.Enter ? 32 : 0 })
    }
  }

  @LocalBuilder
  actions() {
    if (this.vm.step === BackupStep.Setup || this.vm.step === BackupStep.Change) {
      if (this.vm.key) {
        ElementButton({ text: $r('app.string.screen_recovery_key_save_action'), fullWidth: true, variant: 'Outlined',
          leadingIcon: $r('app.media.ic_compound_download'), uiOnClick: () => { this.save(true) } })
      }
      ElementButton({ text: $r('app.string.action_done'), fullWidth: true, uiEnabled: this.vm.key.length > 0,
        uiOnClick: () => {
          if (this.vm.saved) this.finish()
          else this.vm.submit(() => { this.pathStack.pop() })
        } })
    } else {
      ElementButton({
        text: this.vm.step === BackupStep.Enter ? $r('app.string.action_continue') :
          this.vm.step === BackupStep.Password ? $r('app.string.action_reset_identity') :
            this.vm.step === BackupStep.Reset ? $r('app.string.screen_encryption_reset_action_continue_reset') :
              $r('app.string.screen_chat_backup_key_backup_action_disable'),
        fullWidth: true, destructive: this.vm.step !== BackupStep.Enter,
        showProgress: this.vm.busy && (this.vm.step === BackupStep.Disable || this.vm.step === BackupStep.Enter),
        uiEnabled: !this.vm.busy && (this.vm.step === BackupStep.Disable || this.vm.step === BackupStep.Reset || this.vm.input.length > 0),
        uiOnClick: () => this.vm.submit(() => { this.pathStack.pop() })
      })
    }
  }

  private titleText(): string {
    if (this.vm.key) return this.label($r('app.string.screen_recovery_key_save_title'))
    switch (this.vm.step) {
      case BackupStep.Password: return this.label($r('app.string.screen_reset_encryption_password_title'))
      case BackupStep.Reset: return this.label($r('app.string.screen_encryption_reset_title'))
      case BackupStep.Disable: return this.label($r('app.string.screen_key_backup_disable_title'))
      case BackupStep.Change: return this.label($r('app.string.screen_recovery_key_change_title'))
      case BackupStep.Enter: return this.label($r('app.string.screen_recovery_key_confirm_title'))
      default: return this.label($r('app.string.screen_recovery_key_setup_title'))
    }
  }

  private subtitle(): string {
    if (this.vm.key) return this.label($r('app.string.screen_recovery_key_save_description'))
    switch (this.vm.step) {
      case BackupStep.Password: return this.label($r('app.string.screen_reset_encryption_password_subtitle'))
      case BackupStep.Reset: return ''
      case BackupStep.Disable: return this.label($r('app.string.screen_key_backup_disable_description'))
      case BackupStep.Change: return this.label($r('app.string.screen_recovery_key_change_description'))
      case BackupStep.Enter: return this.label($r('app.string.screen_recovery_key_confirm_description'))
      default: return this.label($r('app.string.screen_recovery_key_setup_description'))
    }
  }

  @Builder
  dialogs() {
    if (this.vm.dialog === 'save') {
      ElementConfirmationDialog({
        title: this.label($r('app.string.screen_recovery_key_setup_confirmation_title')),
        content: this.label($r('app.string.screen_recovery_key_setup_confirmation_description')),
        submitText: this.label($r('app.string.action_continue')),
        onSubmitClick: () => this.finish(), onDismiss: () => { this.vm.dialog = '' }
      })
    } else if (this.vm.dialog === 'reset') {
      ElementConfirmationDialog({
        title: this.label($r('app.string.screen_reset_encryption_confirmation_alert_title')),
        content: this.label($r('app.string.screen_reset_encryption_confirmation_alert_subtitle')),
        submitText: this.label($r('app.string.screen_reset_encryption_confirmation_alert_action')),
        destructiveSubmit: true, onDismiss: () => { this.vm.dialog = '' },
        onSubmitClick: () => this.vm.reset(() => { this.pathStack.pop() })
      })
    } else if (this.vm.dialog) {
      ElementErrorDialog({
        title: this.vm.dialog === 'disabled' ? '' : this.label(this.vm.dialog === 'incorrect' ?
          $r('app.string.screen_recovery_key_confirm_error_title') : $r('app.string.common_something_went_wrong')),
        content: this.label(this.vm.dialog === 'disabled' ? $r('app.string.screen_chat_backup_key_storage_disabled_error') :
          this.vm.dialog === 'incorrect' ? $r('app.string.screen_recovery_key_confirm_error_content') :
            $r('app.string.common_something_went_wrong_message')),
        onSubmit: () => { this.vm.dialog = '' }, onDismiss: () => { this.vm.dialog = '' }
      })
    } else if (this.vm.busy && (this.vm.step === BackupStep.Reset || this.vm.step === BackupStep.Password)) {
      ElementProgressDialog({ dismissOutside: this.vm.step === BackupStep.Reset, onDismissRequest: () => this.back() })
    }
  }

  aboutToDisappear(): void {
    this.vm.cancel()
  }

  build() {
    NavDestination() {
      Stack() {
        if (this.vm.step === BackupStep.Root) {
          ElementPreferencePage({ title: this.label($r('app.string.common_encryption')),
            onBackClick: () => this.back(), content: this.preferences })
        } else {
          ElementFlowStepPage({
            iconStyle: this.vm.step === BackupStep.Reset || this.vm.step === BackupStep.Disable ?
              $r('app.media.ic_compound_error_solid') : this.vm.step === BackupStep.Password ?
                $r('app.media.ic_compound_lock_solid') : $r('app.media.ic_compound_key_solid'),
            title: this.titleText(), subTitle: this.subtitle(),
            isScrollable: this.vm.step === BackupStep.Enter || this.vm.step === BackupStep.Reset,
            onBackClick: this.vm.key ? undefined : () => this.back(), content: this.body, buttons: this.actions
          })
        }
        this.dialogs()
      }.width('100%').height('100%')
    }.hideTitleBar(true).backgroundColor(elementTheme.canvas())
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
      this.vm.start(ctx.pathInfo.param as BackupParams)
    })
    .onBackPressed(() => {
      this.back()
      return true
    })
  }
}
