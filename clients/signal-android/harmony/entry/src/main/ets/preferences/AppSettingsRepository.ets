import { pasteboard } from '@kit.BasicServicesKit'
import { promptAction } from '@kit.ArkUI'
import { common } from '@kit.AbilityKit'
import { SignalDatabase } from '../persistence/SignalDatabase'
import { AppSettingsProfile } from '../pages/model/AppSettingsPage/AppSettingsProfile'
import { InAppPaymentsRepository } from './InAppPaymentsRepository'
import { SignalStore } from './SignalStore'
import { BackupFailureState } from './SignalStoreNamespaces'

const DONATE_URL = 'https://signal.org/donate'

export class AppSettingsRepository {
  static isPrimaryDevice(): boolean {
    return SignalStore.get().account.isPrimaryDevice()
  }

  static isUserUnregistered(): boolean {
    return !SignalStore.get().account.isRegistered
  }

  static isClientDeprecated(): boolean {
    return SignalStore.get().misc.isClientDeprecated()
  }

  static hasExpiredGiftBadge(): boolean {
    return SignalStore.get().inAppPayments.getExpiredGiftBadge() !== undefined
  }

  static showInternalPreferences(): boolean {
    return SignalStore.get().internal.isInternalUser()
  }

  static showPayments(): boolean {
    return SignalStore.get().inAppPayments.showPaymentsMenu() &&
      SignalStore.get().payments.mobileCoinPaymentsEnabled()
  }

  static showAppUpdates(): boolean {
    return SignalStore.get().account.isRegistered
  }

  static shouldShowBackupWarning(): boolean {
    const store = SignalStore.get()
    return store.backup.resolveBackupFailureState(store.account.isRegistered) !== BackupFailureState.NONE
  }

  static async loadProfile(): Promise<AppSettingsProfile | null> {
    const row = await SignalDatabase.get().recipients.getSelfProfile()
    if (row === undefined) {
      return null
    }
    const name = `${row['system_contact_name'] ?? row['profile_given_name'] ?? ''}`
    const phone = `${row['e164'] ?? ''}`
    const username = `${row['username'] ?? ''}`
    const about = `${row['about'] ?? row['profile_about'] ?? ''}`
    return {
      name: name.length > 0 ? name : 'Signal',
      formattedPhoneNumber: phone,
      username: username.length > 0 ? `@${username}` : '',
      about,
    }
  }

  static async refreshUnreadPaymentsCount(): Promise<number> {
    return SignalDatabase.get().inAppPayments.getUnreadDonationPaymentCount()
  }

  static async resolveCanManageDonations(): Promise<boolean> {
    const queried = await InAppPaymentsRepository.queryDonationSubscription()
    if (queried !== undefined) {
      return queried
    }
    return SignalStore.get().inAppPayments.hasPaymentMethodAvailable()
  }

  static openDonateInBrowser(): void {
    try {
      const context = getContext() as common.UIAbilityContext
      context.startAbility({
        action: 'ohos.want.action.viewData',
        uri: DONATE_URL,
      })
    } catch (_err) {
      promptAction.showToast({ message: DONATE_URL })
    }
  }

  static onBackupWarningClicked(): void {
    SignalStore.get().backup.acknowledgeBackupCreationError()
  }

  static async copyDonorSubscriberId(): Promise<void> {
    const id = await SignalDatabase.get().inAppPayments.getDonationSubscriberId()
    if (id !== undefined && id.length > 0) {
      const data = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, id)
      const board = pasteboard.getSystemPasteboard()
      await board.setData(data)
      promptAction.showToast({ message: 'Copied subscriber id' })
    }
  }

  static async copyBackupSubscriberId(): Promise<void> {
    promptAction.showToast({ message: 'Backup subscriber id unavailable' })
  }
}