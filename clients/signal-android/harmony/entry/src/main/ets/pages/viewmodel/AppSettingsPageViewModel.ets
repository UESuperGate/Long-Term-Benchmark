import { AppSettingsProfile } from '../model/AppSettingsPage/AppSettingsProfile'

@ObservedV2
export class AppSettingsPageViewModel {
  @Trace profile: AppSettingsProfile | null = null
  @Trace isPrimaryDevice: boolean = true
  @Trace unreadPaymentsCount: number = 0
  @Trace hasExpiredGiftBadge: boolean = false
  @Trace allowManageDonations: boolean = false
  @Trace userUnregistered: boolean = false
  @Trace clientDeprecated: boolean = false
  @Trace showInternalPreferences: boolean = false
  @Trace showPayments: boolean = false
  @Trace showAppUpdates: boolean = false
  @Trace showBackupWarning: boolean = false

  isRegisteredAndUpToDate(): boolean {
    return !this.userUnregistered && !this.clientDeprecated
  }

  onScreenResumed(): void {
    // TODO(data-layer): AppSettingsViewModel.refresh()
  }
}