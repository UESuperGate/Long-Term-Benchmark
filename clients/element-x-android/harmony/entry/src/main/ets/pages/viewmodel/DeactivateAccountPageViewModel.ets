import { DeactivateAccountForm, DeactivateAccountParams } from '../model/DeactivateAccountPage/DeactivateAccountForm'

export interface DeactivationService {
  deactivate(password: string, eraseData: boolean): Promise<void>
}

@ObservedV2
export class DeactivateAccountPageViewModel {
  @Trace form: DeactivateAccountForm = { password: '', eraseData: false }
  @Trace action: string = 'idle'
  private service?: DeactivationService

  setService(service: DeactivationService): void { this.service = service }

  load(params?: DeactivateAccountParams): void {
    this.action = params?.action ?? 'idle'
  }
  setPassword(value: string): void {
    this.form = { password: value.replace(/\r|\n/g, ''), eraseData: this.form.eraseData }
  }
  setEraseData(value: boolean): void { this.form = { password: this.form.password, eraseData: value } }
  submitEnabled(): boolean { return this.action === 'idle' && this.form.password.length > 0 }
  requestDeactivate(): void { if (this.submitEnabled()) this.action = 'confirming' }
  async confirmDeactivate(onSuccess: () => void): Promise<void> {
    if (this.action !== 'confirming' && this.action !== 'failure') return
    this.action = 'loading'
    try {
      if (!this.service) throw new Error('Deactivation service unavailable')
      await this.service.deactivate(this.form.password, this.form.eraseData)
      this.action = 'success'
      onSuccess()
    } catch (_) {
      this.action = 'failure'
    }
  }
  retryDeactivate(onSuccess: () => void): Promise<void> {
    this.action = 'failure'
    return this.confirmDeactivate(onSuccess)
  }
  closeDialog(): void { this.action = 'idle' }
}
