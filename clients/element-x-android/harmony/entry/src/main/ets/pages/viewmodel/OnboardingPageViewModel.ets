export interface OnboardingParams {
  isAddingAccount?: boolean
  showBackButton?: boolean
  accountProvider?: string
  loginHint?: string
  forcedProvider?: string
  mustChooseAccountProvider?: boolean
  showDeveloperSettings?: boolean
  logo?: Resource
  requestPermission?: boolean
  bugReportsAvailable?: boolean
}

@ObservedV2
export class OnboardingPageViewModel {
  readonly version: string = '26.09.3'
  readonly productionApplicationName: string = 'Element'
  @Trace adding: boolean = false
  @Trace back: boolean = false
  @Trace developer: boolean = false
  @Trace qr: boolean = true
  @Trace create: boolean = true
  @Trace choose: boolean = false
  @Trace provider: string = ''
  @Trace logo?: Resource
  @Trace report: boolean = false
  @Trace loading: boolean = false
  @Trace dialog: string = ''
  loginHint?: string
  private available: boolean = true
  private lastTap: number = 0
  private count: number = 0

  configure(params: OnboardingParams): void {
    this.adding = params.isAddingAccount ?? false
    this.back = params.showBackButton ?? false
    this.developer = params.showDeveloperSettings ?? false
    this.logo = params.logo
    this.provider = params.forcedProvider ?? params.accountProvider ?? ''
    this.choose = params.mustChooseAccountProvider ?? false
    this.qr = !params.accountProvider
    this.create = !this.choose && !this.provider
    this.loginHint = params.forcedProvider ? undefined : params.loginHint
    this.available = params.bugReportsAvailable ?? true
    if (params.requestPermission) {
      // OVERLAY: ConfirmationDialog4
      this.dialog = 'ConfirmationDialog4'
    }
  }

  tapVersion(): void {
    if (!this.available) return
    const now = Date.now()
    this.count = now - this.lastTap >= 2000 ? 1 : this.count + 1
    this.lastTap = now
    this.report = this.count >= 7
  }

  submit(): string {
    if (this.loading || this.dialog) return ''
    return this.provider ? this.provider : ''
  }
}
