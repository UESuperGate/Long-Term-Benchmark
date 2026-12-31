import { SettingsTextRow } from './components/AppSettingsPage/SettingsTextRow'
import { AppSettingsPageViewModel } from './viewmodel/AppSettingsPageViewModel'

@ComponentV2
export struct AppSettingsPage {
  @Param onNavigate: (name: string) => void = (_name: string) => {}
  @Local model: AppSettingsPageViewModel = new AppSettingsPageViewModel()

  aboutToAppear(): void {
    this.model.onScreenResumed()
  }

  private navigateTo(target: string): void {
  const shellChildren = ['AppSettingsPage', 'HelpPage', 'InvitePage', 'LinkDevicePage']
    if (shellChildren.includes(target)) {
      this.onNavigate(target)
    } else {
      this.queryNavigationInfo()?.pathStack.pushPathByName(target, null)
    }
  }

  private navigateBack(): void {
    const stack = this.queryNavigationInfo()?.pathStack
    if (stack !== undefined) {
      stack.pop()
    }
  }

  @Builder
  SettingsDivider() {
    Divider().strokeWidth(1).color($r('app.color.signal_colorOutline')).margin({ top: 4, bottom: 4 })
  }

  build() {
    Column() {
      Row() {
        Image($r('app.media.symbol_arrow_start_24'))
          .width(24)
          .height(24)
          .onClick(() => this.navigateBack())
        Text($r('app.string.AppSettingsScreen__settings'))
          .fontSize(20)
          .fontColor($r('app.color.signal_colorOnSurface'))
          .margin({ left: 16 })
      }
      .width('100%')
      .height(56)
      .padding({ left: 16, right: 16 })
      .alignItems(VerticalAlign.Center)

      Scroll() {
        Column() {
          if (this.model.profile !== null) {
            Row() {
              Column()
                .width(80)
                .height(80)
                .borderRadius(40)
                .backgroundColor($r('app.color.signal_colorSurfaceVariant'))
                .margin({ top: 24, bottom: 24 })
              Column() {
                Text(this.model.profile.name)
                  .fontSize(22)
                  .fontWeight(FontWeight.Medium)
                  .fontColor($r('app.color.signal_colorOnSurface'))
                if (this.model.profile.formattedPhoneNumber.length > 0) {
                  Text(this.model.profile.formattedPhoneNumber)
                    .fontSize(14)
                    .fontColor($r('app.color.signal_text_secondary'))
                    .margin({ top: 4 })
                }
                if (this.model.profile.username.length > 0) {
                  Text(this.model.profile.username)
                    .fontSize(14)
                    .fontColor($r('app.color.signal_text_secondary'))
                    .margin({ top: 4 })
                }
                if (this.model.profile.about.length > 0) {
                  Text(this.model.profile.about)
                    .fontSize(14)
                    .fontColor($r('app.color.signal_text_secondary'))
                    .margin({ top: 8 })
                }
              }
              .alignItems(HorizontalAlign.Start)
              .margin({ left: 24, right: 12 })
              .layoutWeight(1)
              if (this.model.profile.username.length > 0) {
                Image($r('app.media.symbol_qrcode_24'))
                  .width(20)
                  .height(20)
                  .padding(8)
                  .borderRadius(18)
                  .backgroundColor($r('app.color.signal_colorSurfaceVariant'))
                  .onClick(() => this.navigateTo('UsernameLinkSettingsPage'))
              }
            }
            .width('100%')
            .padding({ left: 16, right: 16 })
            .alignItems(VerticalAlign.Center)
            .onClick(() => this.navigateTo('EditProfilePage'))
          }

          if (this.model.showBackupWarning) {
            this.SettingsDivider()
            SettingsTextRow({
              label: $r('app.string.AppSettingsScreen__backups'),
              icon: $r('app.media.symbol_backup_24'),
              onRowClick: () => this.navigateTo('BackupsSettingsPage')
            })
            this.SettingsDivider()
          }

          SettingsTextRow({
            label: $r('app.string.AccountSettingsFragment__account'),
            icon: $r('app.media.symbol_person_circle_24'),
            rowEnabled: this.model.isRegisteredAndUpToDate(),
            onRowClick: () => {
              const target = this.model.isPrimaryDevice ? 'AccountSettingsPage' : 'LinkedDeviceAccountSettingsPage'
              this.navigateTo(target)
            }
          })

          if (this.model.isPrimaryDevice) {
            SettingsTextRow({
              label: $r('app.string.AppSettingsScreen__linked_devices'),
              icon: $r('app.media.symbol_devices_24'),
              rowEnabled: this.model.isRegisteredAndUpToDate(),
              onRowClick: () => this.onNavigate('LinkDevicePage')
            })
          }

          SettingsTextRow({
            label: $r('app.string.AppSettingsScreen__donate_to_signal'),
            icon: $r('app.media.symbol_heart_24'),
            showTrailingInfo: this.model.hasExpiredGiftBadge,
            onRowClick: () => {
              if (this.model.allowManageDonations) {
                this.navigateTo('ManageDonationsPage')
              } else {
                // TODO(data-layer): open donate URL CommunicationActions.openBrowserLink
              }
            }
          })

          this.SettingsDivider()

          SettingsTextRow({
            label: $r('app.string.preferences__appearance'),
            icon: $r('app.media.symbol_appearance_24'),
            onRowClick: () => this.navigateTo('AppearanceSettingsPage')
          })

          SettingsTextRow({
            label: $r('app.string.preferences_chats__chats'),
            icon: $r('app.media.symbol_chat_24'),
            rowEnabled: this.model.isRegisteredAndUpToDate(),
            onRowClick: () => this.navigateTo('ChatsSettingsPage')
          })

          SettingsTextRow({
            label: $r('app.string.AppSettingsScreen__stories'),
            icon: $r('app.media.symbol_stories_24'),
            rowEnabled: this.model.isRegisteredAndUpToDate(),
            onRowClick: () => this.navigateTo('StorySettingsPage')
          })

          SettingsTextRow({
            label: $r('app.string.AppSettingsScreen__notifications'),
            icon: $r('app.media.symbol_bell_24'),
            rowEnabled: this.model.isRegisteredAndUpToDate(),
            onRowClick: () => this.navigateTo('NotificationsSettingsPage')
          })

          SettingsTextRow({
            label: $r('app.string.preferences__privacy'),
            icon: $r('app.media.symbol_lock_24'),
            rowEnabled: this.model.isRegisteredAndUpToDate(),
            onRowClick: () => this.navigateTo('PrivacySettingsPage')
          })

          SettingsTextRow({
            label: $r('app.string.AppSettingsScreen__backups'),
            icon: $r('app.media.symbol_backup_24'),
            rowEnabled: this.model.isRegisteredAndUpToDate(),
            onRowClick: () => this.navigateTo('BackupsSettingsPage')
          })

          SettingsTextRow({
            label: $r('app.string.preferences__data_and_storage'),
            icon: $r('app.media.symbol_data_24'),
            onRowClick: () => this.navigateTo('DataAndStorageSettingsPage')
          })

          if (this.model.showAppUpdates) {
            SettingsTextRow({
              label: 'App updates',
              icon: $r('app.media.symbol_calendar_24'),
              onRowClick: () => this.navigateTo('AppUpdatesSettingsPage')
            })
          }

          if (this.model.isPrimaryDevice && this.model.showPayments) {
            this.SettingsDivider()
            SettingsTextRow({
              label: $r('app.string.AppSettingsScreen__payments'),
              icon: $r('app.media.symbol_payment_24'),
              trailingCount: this.model.unreadPaymentsCount,
              onRowClick: () => this.navigateTo('PaymentsPage')
            })
          }

          this.SettingsDivider()

          SettingsTextRow({
            label: $r('app.string.preferences__help'),
            icon: $r('app.media.symbol_help_24'),
            onRowClick: () => this.onNavigate('HelpPage')
          })

          SettingsTextRow({
            label: $r('app.string.AppSettingsFragment__invite_your_friends'),
            icon: $r('app.media.symbol_invite_24'),
            onRowClick: () => this.onNavigate('InvitePage')
          })

          if (this.model.showInternalPreferences) {
            this.SettingsDivider()
            SettingsTextRow({
              label: 'Labs',
              icon: $r('app.media.symbol_flash_24'),
              onRowClick: () => this.navigateTo('LabsSettingsPage')
            })
            SettingsTextRow({
              label: $r('app.string.AppSettingsScreen__internal_preferences'),
              icon: $r('app.media.symbol_key_24'),
              onRowClick: () => this.navigateTo('InternalSettingsPage')
            })
          }
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
        .padding({ bottom: 24 })
      }
      .align(Alignment.TopStart)
      .layoutWeight(1)
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.signal_background_primary'))
    .alignItems(HorizontalAlign.Start)
  }
}