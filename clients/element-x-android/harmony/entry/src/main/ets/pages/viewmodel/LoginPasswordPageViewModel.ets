export interface LoginPasswordParams {
  initialLogin?: string
  serverName?: string
}

export type LoginPasswordError = 'invalid' | 'deactivated' | 'unknown' | ''

@ObservedV2
export class LoginPasswordPageViewModel {
  @Trace login: string = ''
  @Trace password: string = ''
  // TODO(data-layer) AccountProviderDataSource defaults to matrix.org, but can select an enterprise or recent provider.
  @Trace serverName: string = 'matrix.org'
  @Trace loading: boolean = false
  @Trace error: LoginPasswordError = ''

  load(params?: LoginPasswordParams): void {
    this.login = params?.initialLogin ?? ''
    this.serverName = params?.serverName ?? 'matrix.org'
  }

  submitEnabled(): boolean {
    return this.error === '' && this.login.length > 0 && this.password.length > 0
  }

  setLogin(value: string): void {
    this.login = value.replace(/[\r\n]/g, '')
  }

  setPassword(value: string): void {
    this.password = value.replace(/[\r\n]/g, '')
  }

  submit(): void {
    if (!this.submitEnabled() || this.loading) return
    // An authentication service must create and persist the Matrix session before the root can change.
    // Keep the form available when that service has not yet been integrated.
    this.error = 'unknown'
  }

  clearError(): void {
    this.error = ''
  }
}
