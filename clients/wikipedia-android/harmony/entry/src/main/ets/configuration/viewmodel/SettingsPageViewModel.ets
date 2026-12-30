import { RoutePayload } from '../../launch/RoutePayload'
import { mainShell } from '../../launch/MainShell'
import { wikiTheme } from '../WikiTheme'
import { SettingsPrompt } from '../model/SettingsPage/SettingsPrompt'
import { common } from '@kit.AbilityKit'
import { i18n } from '@kit.LocalizationKit'
import { SettingsStore } from '../model/SettingsStore'
import { wikipediaLanguages } from './WikipediaLanguagesPageViewModel'
import { bundleManager } from '@kit.AbilityKit'
import { deviceInfo } from '@kit.BasicServicesKit'
import { AuthClient } from '../../identity/model/AuthClient'
import { CommunityPreferences } from '../../shared/CommunityPreferences'

interface ContributionDonation { dateTime?: string }
interface CachedEditingStats { totalEditCount?: number }
interface CachedYearStats { editingStats?: CachedEditingStats | null }

@ObservedV2
export class SettingsPageViewModel {
  stack: NavPathStack = new NavPathStack()
  @Trace prompt?: SettingsPrompt
  @Trace iconSheet: boolean = false
  @Trace developer: boolean = false
  @Trace yearAvailable: boolean = false
  @Trace yearEnabled: boolean = true
  @Trace previews: boolean = true
  @Trace collapse: boolean = true
  @Trace editorAvailable: boolean = false
  @Trace visual: boolean = true
  @Trace iconAvailable: boolean = false
  @Trace customIcon: boolean = false
  @Trace recommended: boolean = false
  @Trace needsInterests: boolean = true
  @Trace reminderAvailable: boolean = false
  @Trace reminders: boolean = false
  @Trace donationAmount: string = ''
  @Trace frequency: number = 0
  reminderConfirmed: boolean = false
  hasDonations: boolean = false
  @Trace semanticAvailable: boolean = false
  @Trace semantic: boolean = true
  @Trace syncAvailable: boolean = true
  @Trace sync: boolean = false
  @Trace downloads: boolean = true
  @Trace wifiOnly: boolean = false
  @Trace images: boolean = true
  @Trace offline: boolean = false
  @Trace expiryDays: number = 90
  @Trace languages: string = i18n.System.getDisplayLanguage(i18n.System.getSystemLanguage(), i18n.System.getSystemLanguage())
  private initialLanguages: string = ''
  private snapshotInitialized: boolean = false
  private result: number = 0

  private context(ui: UIContext): common.UIAbilityContext {
    return ui.getHostContext() as common.UIAbilityContext
  }

  private read(ui: UIContext): void {
    const ctx = this.context(ui)
    wikipediaLanguages.load(ctx)
    this.developer = SettingsStore.readBoolean(ctx, 'showDeveloperSettings', false)
    this.yearEnabled = SettingsStore.readBoolean(ctx, 'isYearInReviewEnabled', true)
    this.previews = SettingsStore.readBoolean(ctx, 'showLinkPreviews', true)
    this.collapse = SettingsStore.readBoolean(ctx, 'collapseTables', true)
    this.downloads = SettingsStore.readBoolean(ctx, 'downloadReadingListArticles', true)
    this.wifiOnly = SettingsStore.readBoolean(ctx, 'downloadOnlyOverWiFi', false)
    this.images = SettingsStore.readBoolean(ctx, 'showImages', true)
    this.offline = SettingsStore.readBoolean(ctx, 'preferOfflineContent', false)
    this.semantic = SettingsStore.readBoolean(ctx, 'semanticSearchEnabled', true)
    this.semanticAvailable = SettingsStore.readBoolean(ctx, 'semanticSearchIsTestActive', false)
    this.sync = SettingsStore.readBoolean(ctx, 'syncReadingLists', false)
    this.visual = SettingsStore.readNumber(ctx, 'editorModeChoice', 0) === 0
    this.recommended = SettingsStore.readBoolean(ctx, 'recommendedReadingListEnabled', false)
    const interests = SettingsStore.readString(ctx, 'recommendedReadingListInterests', '[]')
    this.needsInterests = SettingsStore.readString(ctx, 'recommendedReadingListSource', 'INTERESTS') === 'INTERESTS' &&
      interests === '[]'
    this.customIcon = SettingsStore.readString(ctx, 'selectedAppIcon', 'DefaultIcon') === 'YIR25Icon'
    this.iconAvailable = false
    const statsJson = SettingsStore.readString(ctx, 'yirCachedStats', '{}')
    const donationsJson = SettingsStore.readString(ctx, 'donationResults', '[]')
    try {
      const stats = JSON.parse(statsJson) as Record<string, CachedYearStats>
      const donations = JSON.parse(donationsJson) as ContributionDonation[]
      const hasContribution = donations.some((donation: ContributionDonation) => {
        const day = (donation.dateTime ?? '').slice(0, 10)
        return day >= '2025-12-01' && day <= '2026-11-30' && !isNaN(Date.parse(day))
      })
      this.iconAvailable = !!stats['2026'] && ((stats['2026'].editingStats?.totalEditCount ?? 0) > 0 || hasContribution)
      this.hasDonations = donations.length > 0
    } catch (_) {
      this.hasDonations = false
    }
    const today = new Date()
    const todayEpochDay = Math.floor(Date.UTC(today.getFullYear(), today.getMonth(), today.getDate()) / 86400000)
    const created = SettingsStore.readNumber(ctx, 'tempAccountCreateDay', 0)
    this.expiryDays = Math.max(0, 90 - (todayEpochDay - created))
    this.languages = wikipediaLanguages.codes.map((code: string) => wikipediaLanguages.title(code)).join(', ')
    if (!this.snapshotInitialized) {
      this.initialLanguages = wikipediaLanguages.codes.join(',')
      this.snapshotInitialized = true
    }
  }

  setOption(ui: UIContext, key: string): void {
    const ctx = this.context(ui)
    switch (key) {
      case 'showLinkPreviews': this.previews = !this.previews; SettingsStore.write(ctx, key, this.previews); break
      case 'collapseTables': this.collapse = !this.collapse; SettingsStore.write(ctx, key, this.collapse); break
      case 'downloadReadingListArticles': this.downloads = !this.downloads; SettingsStore.write(ctx, key, this.downloads); break
      case 'downloadOnlyOverWiFi': this.wifiOnly = !this.wifiOnly; SettingsStore.write(ctx, key, this.wifiOnly); break
      case 'showImages': this.images = !this.images; SettingsStore.write(ctx, key, this.images); break
      case 'preferOfflineContent': this.offline = !this.offline; SettingsStore.write(ctx, key, this.offline); break
      case 'semanticSearchEnabled': this.semantic = !this.semantic; SettingsStore.write(ctx, key, this.semantic); break
    }
  }

  attach(ctx: NavDestinationContext): void {
    this.stack = ctx.pathStack
  }

  back(): void {
    if (this.prompt) {
      this.prompt = undefined
    } else if (this.result !== 0) {
      this.stack.pop(this.result)
    } else {
      this.stack.pop()
    }
  }

  languageSettings(): void {
    this.stack.pushPathByName('WikipediaLanguagesPage', { invokeSource: 'SETTINGS' } as RoutePayload, (popInfo: PopInfo) => {
      this.languages = wikipediaLanguages.codes.map((code: string) => wikipediaLanguages.title(code)).join(', ')
      if (wikipediaLanguages.codes.join(',') !== this.initialLanguages) {
        this.result = 1
      }
    })
  }

  feedSettings(): void {
    this.stack.pushPathByName('HomeFeedSettingsPage', undefined, () => {
      // SettingsActivity.kt:36 compares an order list to a disabled-language map, always unequal.
      this.result = 2
    })
  }

  themeName(): Resource {
    return [$r('app.string.color_theme_light'), $r('app.string.color_theme_dark'),
      $r('app.string.color_theme_black'), $r('app.string.color_theme_sepia')][wikiTheme.mode]
  }

  toggleYear(ui: UIContext): void {
    if (!this.yearEnabled) {
      this.yearEnabled = true
      SettingsStore.write(this.context(ui), 'isYearInReviewEnabled', true)
      return
    }
    this.prompt = new SettingsPrompt($r('app.string.year_in_review_disable_title'),
      $r('app.string.year_in_review_setting_subtitle'), $r('app.string.year_in_review_disable_negative_button'),
      $r('app.string.year_in_review_disable_positive_button'), () => {
        SettingsStore.write(this.context(ui), 'yirCachedStats', '{}')
        this.yearEnabled = false
        SettingsStore.write(this.context(ui), 'isYearInReviewEnabled', false)
      })
  }

  toggleSync(ui: UIContext): void {
    if (!mainShell.accountName) {
      this.prompt = new SettingsPrompt($r('app.string.reading_list_preference_login_to_enable_sync_dialog_title'),
        $r('app.string.reading_list_preference_login_to_enable_sync_dialog_text'),
        $r('app.string.reading_list_preference_login_to_enable_sync_dialog_cancel'),
        $r('app.string.reading_list_preference_login_to_enable_sync_dialog_login'),
        () => this.stack.pushPathByName('LoginPage', { login_request_source: 'settings' } as RoutePayload))
    } else if (this.sync) {
      this.prompt = new SettingsPrompt($r('app.string.preference_dialog_of_turning_off_reading_list_sync_title', mainShell.accountName),
        $r('app.string.preference_dialog_of_turning_off_reading_list_sync_text', mainShell.accountName),
        $r('app.string.reading_lists_confirm_remote_delete_no'), $r('app.string.reading_lists_confirm_remote_delete_yes'),
        () => { this.sync = false; SettingsStore.write(this.context(ui), 'syncReadingLists', false)
          SettingsStore.write(this.context(ui), 'readingListsRemoteSetupPending', false)
          SettingsStore.write(this.context(ui), 'readingListsRemoteDeletePending', true) })
    } else {
      this.sync = true
      SettingsStore.write(this.context(ui), 'syncReadingLists', true)
      SettingsStore.write(this.context(ui), 'readingListsRemoteSetupPending', true)
      SettingsStore.write(this.context(ui), 'readingListsRemoteDeletePending', false)
    }
  }

  logout(ui: UIContext): void {
    this.prompt = new SettingsPrompt('', mainShell.temporary ? $r('app.string.temp_account_end_session_confirm') :
      $r('app.string.logout_prompt'), $r('app.string.logout_dialog_cancel_button_text'),
      mainShell.temporary ? $r('app.string.temp_account_end_session') : $r('app.string.preference_title_logout'), () => {
        // TODO(data-layer) Clear account and reading-list sync metadata.
        this.sync = false
        SettingsStore.write(this.context(ui), 'syncReadingLists', false)
        SettingsStore.write(this.context(ui), 'readingListsLastSyncTime', '')
        SettingsStore.write(this.context(ui), 'readingListsRemoteSetupPending', false)
        SettingsStore.write(this.context(ui), 'readingListsRemoteDeletePending', false)
        SettingsStore.write(this.context(ui), 'SEHighestPriorityEnabled', false)
        SettingsStore.write(this.context(ui), 'pushNotificationTokenSubscribed', false)
        SettingsStore.write(this.context(ui), 'pushNotificationTokenOld', '')
        SettingsStore.write(this.context(ui), 'lastBackgroundLoginDateTime', '')
        SettingsStore.write(this.context(ui), 'tempAccountWelcomeShown', false)
        SettingsStore.write(this.context(ui), 'tempAccountDialogShown', false)
        SettingsStore.write(this.context(ui), 'tempAccountCreateDay', 0)
        SettingsStore.write(this.context(ui), 'impactLastQueryTime', 0)
        SettingsStore.write(this.context(ui), 'impactLastResponseBody', '{}')
        AuthClient.clearSession().catch(() => {})
        CommunityPreferences.clearNotificationCache(this.context(ui)).catch(() => {})
        try {
          const stats = JSON.parse(SettingsStore.readString(this.context(ui), 'yirCachedStats', '{}')) as Record<string, CachedYearStats>
          Object.keys(stats).forEach((year: string) => { stats[year].editingStats = null })
          SettingsStore.write(this.context(ui), 'yirCachedStats', JSON.stringify(stats))
        } catch (_) { /* A malformed cache is already unusable. */ }
        mainShell.accountName = ''
        mainShell.unreadCount = 0
        mainShell.temporary = false
        this.stack.pop(3)
      })
  }

  vanish(ui: UIContext): void {
    this.prompt = new SettingsPrompt($r('app.string.account_vanish_request_confirm_title'),
      $r('app.string.account_vanish_request_confirm'), $r('app.string.logout_dialog_cancel_button_text'),
      $r('app.string.account_vanish_request_title'), () => {
        this.stack.replacePathByName('SingleWebViewPage', {
          url: ui.getHostContext()!.resourceManager.getStringSync($r('app.string.account_vanish_url').id), isWebForm: true
        })
      }, true)
  }

  selectIcon(custom: boolean, ui: UIContext): void {
    this.customIcon = custom
    SettingsStore.write(this.context(ui), 'selectedAppIcon', custom ? 'YIR25Icon' : 'DefaultIcon')
    this.iconSheet = false
    ui.getPromptAction().showToast({ message: $r('app.string.settings_app_icon_updated') })
  }

  clearHistory(ui: UIContext): void {
    ui.getPromptAction().showToast({ message: this.hasDonations ?
      $r('app.string.donation_history_deleted_message_snackbar') :
      $r('app.string.donation_history_no_history_message_snackbar') })
    if (this.hasDonations) SettingsStore.write(this.context(ui), 'donationResults', '[]')
    this.hasDonations = false
  }

  articles(ui: UIContext): string {
    return ui.getHostContext()?.resourceManager.getPluralStringValueSync(
      $r('app.plural.donation_reminders_text_articles').id, this.frequency).replace(/%(?:1\$)?d/g, this.frequency.toString()) ?? ''
  }

  resume(ui: UIContext): void {
    this.read(ui)
    if (this.reminderConfirmed) {
      this.reminderConfirmed = false
      ui.getPromptAction().showToast({ message: $r('app.string.donation_reminders_snacbkbar_confirmation_label',
        this.donationAmount, this.articles(ui)) })
    }
  }

  external(ui: UIContext, link: ResourceStr): void {
    const ctx = ui.getHostContext() as common.UIAbilityContext
    const uri = typeof link === 'string' ? link : ui.getHostContext()!.resourceManager.getStringSync(link.id)
    ctx.startAbility({ action: 'ohos.want.action.viewData', uri: uri }).catch(() => {
      ui.getPromptAction().showToast({ message: $r('app.string.error_browser_not_found') })
    })
  }

  feedback(ui: UIContext): void {
    const ctx = this.context(ui)
    const version = bundleManager.getBundleInfoForSelfSync(bundleManager.BundleFlag.GET_BUNDLE_INFO_DEFAULT).versionName
    let installId = SettingsStore.readString(ctx, 'readingAppInstallID')
    if (!installId) {
      installId = 'xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx'.replace(/[xy]/g, (letter: string) => {
        const random = Math.floor(Math.random() * 16)
        return (letter === 'x' ? random : (random & 3) | 8).toString(16)
      })
      SettingsStore.write(ctx, 'readingAppInstallID', installId)
    }
    const subject = 'Android App ' + version + ' Feedback'
    const body = '\n\nVersion: ' + version + ' \nDevice: ' + deviceInfo.brand + ' ' + deviceInfo.productModel +
      ' (SDK: ' + deviceInfo.sdkApiVersion + ')\nAppInstallId: ' + installId
    this.external(ui, 'mailto:android-support@wikimedia.org?subject=' + encodeURIComponent(subject) +
      '&body=' + encodeURIComponent(body))
  }
}
