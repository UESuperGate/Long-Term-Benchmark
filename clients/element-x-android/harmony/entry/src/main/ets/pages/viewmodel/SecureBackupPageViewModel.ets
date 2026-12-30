import { BackupParams, BackupStep, Recovery, Storage, BackupService } from '../model/SecureBackupPage/Backup'
import { RecoveryKeyViewState } from '../../components/RecoveryKeyView/RecoveryKeyViewModels'

@ObservedV2
export class SecureBackupPageViewModel {
  @Trace step: BackupStep = BackupStep.Root
  @Trace storage: Storage = Storage.Checking
  @Trace recovery: Recovery = Recovery.Unknown
  @Trace busy: boolean = false
  @Trace dialog: string = ''
  @Trace key: string = ''
  @Trace input: string = ''
  @Trace saved: boolean = false
  @Trace visible: boolean = false
  @Trace invalidPassword: boolean = false
  private direct: boolean = false
  private service?: BackupService
  private operationId: number = 0

  start(params?: BackupParams): void {
    this.service = params?.service
    const target = params?.initialElement ?? params?.mode
    if (target === 'EnterRecoveryKey') this.step = BackupStep.Enter
    if (target === 'SetUpRecovery') this.step = BackupStep.Setup
    if (target === 'ResetIdentity') this.step = BackupStep.Reset
    this.direct = this.step !== BackupStep.Root
    if (!this.direct) this.checkStorage()
  }

  cancel(): void {
    this.operationId += 1
    this.busy = false
  }

  private run(operation: () => Promise<void>, success: () => void, failure: () => void): void {
    if (this.busy) return
    this.busy = true
    const request = ++this.operationId
    operation().then(() => {
      if (request !== this.operationId) return
      this.busy = false
      success()
    }).catch((error: Error) => {
      if (request !== this.operationId) return
      console.error(`Secure backup operation failed: ${error.message}`)
      this.busy = false
      failure()
    })
  }

  checkStorage(): void {
    this.storage = Storage.Checking
    if (!this.service) { this.storage = Storage.Failed; return }
    const service = this.service
    if (this.busy) return
    this.busy = true
    const request = ++this.operationId
    service.readStatus().then((status) => {
      if (request !== this.operationId) return
      this.busy = false
      this.storage = status.storage
      this.recovery = status.recovery
    }).catch((error: Error) => {
      if (request !== this.operationId) return
      console.error(`Backup status read failed: ${error.message}`)
      this.busy = false
      this.storage = Storage.Failed
    })
  }

  toggle(): void {
    if (this.busy) return
    if (this.storage === Storage.Enabled) this.step = BackupStep.Disable
    else if (this.storage === Storage.Failed) this.checkStorage()
    else if (this.storage === Storage.Disabled) {
      if (!this.service) { this.dialog = 'error'; return }
      const service = this.service
      this.storage = Storage.Checking
      this.run(() => service.enableBackup(), () => { this.storage = Storage.Enabled }, () => {
        this.storage = Storage.Disabled
        this.dialog = 'error'
      })
    }
  }

  openRecovery(): void {
    if (this.storage !== Storage.Enabled) {
      this.dialog = 'disabled'
      return
    }
    this.step = this.recovery === Recovery.Disabled ? BackupStep.Setup :
      this.recovery === Recovery.Enabled ? BackupStep.Change : BackupStep.Enter
  }

  keyState(): RecoveryKeyViewState {
    return {
      recoveryKeyUserStory: this.step === BackupStep.Enter ? 'Confirm' : this.step === BackupStep.Change ? 'Change' : 'Setup',
      formattedRecoveryKey: this.key || undefined,
      displayTextFieldContents: this.visible,
      inProgress: this.busy && this.step !== BackupStep.Enter
    }
  }

  generate(): void {
    if (this.key.length > 0) return
    if (!this.service || this.busy) { this.dialog = 'error'; return }
    this.busy = true
    const request = ++this.operationId
    this.service.generateRecoveryKey().then((key: string) => {
      if (request !== this.operationId) return
      this.busy = false
      this.key = key
    }).catch((error: Error) => {
      if (request !== this.operationId) return
      console.error(`Recovery key generation failed: ${error.message}`)
      this.busy = false
      this.dialog = 'error'
    })
  }

  submit(close: () => void): void {
    if (this.busy) return
    if (this.step === BackupStep.Disable) {
      if (!this.service) { this.dialog = 'error'; return }
      const service = this.service
      this.storage = Storage.Disabling
      this.run(() => service.disableBackup(), () => {
        this.storage = Storage.Disabled
        this.recovery = Recovery.Disabled
        this.back(close)
      }, () => {
        this.storage = Storage.Enabled
        this.dialog = 'error'
      })
    } else if (this.step === BackupStep.Enter && this.input.length > 0) {
      if (!this.service) { this.dialog = 'error'; return }
      const service = this.service
      this.visible = false
      this.run(() => service.confirmRecoveryKey(this.input), () => {
        this.recovery = Recovery.Enabled
        this.back(close)
      }, () => { this.dialog = 'incorrect' })
    } else if (this.step === BackupStep.Reset) {
      this.dialog = 'reset'
    } else if (this.step === BackupStep.Password && this.input.length > 0) {
      if (!this.service) { this.dialog = 'error'; return }
      const service = this.service
      this.run(() => service.verifyPassword(this.input), () => {
        this.input = ''
        close()
      }, () => { this.invalidPassword = true })
    } else if (this.key && !this.saved) {
      this.dialog = 'save'
    }
  }

  reset(close: () => void): void {
    this.dialog = ''
    if (!this.service || this.busy) { this.dialog = 'error'; return }
    this.busy = true
    const request = ++this.operationId
    this.service.resetIdentity().then((method) => {
      if (request !== this.operationId) return
      this.busy = false
      if (method === 'password') this.step = BackupStep.Password
      else close()
    }).catch((error: Error) => {
      if (request !== this.operationId) return
      console.error(`Identity reset failed: ${error.message}`)
      this.busy = false
      this.dialog = 'error'
    })
  }

  finish(close: () => void): void {
    this.dialog = ''
    this.key = ''
    this.saved = false
    this.recovery = Recovery.Unknown
    this.back(close)
    if (!this.direct) this.checkStorage()
  }

  back(close: () => void): void {
    if (this.dialog) {
      this.dialog = ''
      return
    }
    if (this.key || (this.step === BackupStep.Password && this.busy)) return
    if (this.busy && this.step === BackupStep.Reset) {
      this.cancel()
      return
    }
    this.cancel()
    if (this.storage === Storage.Disabling) this.storage = Storage.Enabled
    this.input = ''
    this.visible = false
    this.invalidPassword = false
    if (this.step === BackupStep.Password) this.step = BackupStep.Reset
    else if (this.direct || this.step === BackupStep.Root) close()
    else this.step = BackupStep.Root
  }
}
