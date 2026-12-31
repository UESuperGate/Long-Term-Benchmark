import { AccountSettingsDialogLayer } from './components/AccountSettingsPage/AccountSettingsDialogs'
import { AccountSettingsLoadState } from './model/AccountSettingsPage/AccountSettingsDialogState'
import { TwoFactorMethod, TwoFactorMethodKind } from './model/AccountSettingsPage/TwoFactorMethod'
import { AccountSettingsPageViewModel } from './viewmodel/AccountSettingsPageViewModel'
import { CreateSvrPinNavParams, TwoFactorNameEntryNavParams } from './NavigationParams'

const LEARN_MORE_SIGNAL_LOGIN = 'https://support.signal.org/hc/articles/11197884108826'
const LEARN_MORE_TWO_FACTOR = 'https://support.signal.org/hc/articles/11228705649690'

@Builder
export function AccountSettingsPageBuilder() {
  AccountSettingsPage()
}

@ComponentV2
export struct AccountSettingsPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local private vm: AccountSettingsPageViewModel = new AccountSettingsPageViewModel()

  private openLearnMore(url: string): void {
    // UNWIRED: AccountSettingsFragment.kt:200 — CommunicationActions.openBrowserLink
  }

  private navigateBack(): void {
    this.pathStack.pop()
  }

  private kindLabel(kind: TwoFactorMethodKind): Resource {
    if (kind === TwoFactorMethodKind.AUTHENTICATOR_APP) {
      return $r('app.string.AccountSettingsFragment__authenticator_app')
    }
    if (kind === TwoFactorMethodKind.PASSKEY) {
      return $r('app.string.AccountSettingsFragment__passkey')
    }
    return $r('app.string.AccountSettingsFragment__two_factor_method')
  }

  @Builder
  private sectionHeader(title: Resource, showBeta: boolean = false) {
    Row({ space: 8 }) {
      Text(title)
        .fontSize(14)
        .fontColor($r('app.color.signal_colorPrimary'))
        .fontWeight(FontWeight.Medium)
      if (showBeta) {
        Text($r('app.string.SignalLoginBeta__beta'))
          .fontSize(12)
          .fontColor($r('app.color.signal_colorOnPrimaryContainer'))
          .padding({ left: 6, right: 6, top: 2, bottom: 2 })
          .backgroundColor($r('app.color.signal_colorPrimaryContainer'))
          .borderRadius(4)
      }
    }
    .width('100%')
    .padding({
      left: $r('app.float.gutter'),
      right: $r('app.float.gutter'),
      top: 16,
      bottom: 12
    })
    .alignItems(VerticalAlign.Center)
    .justifyContent(FlexAlign.Start)
  }

  @Builder
  private sectionFooter(body: Resource, learnTag: string) {
    Row() {
      Text(body)
        .fontSize(14)
        .fontColor($r('app.color.signal_colorOnSurfaceVariant'))
      Text(' ')
      Text($r('app.string.AccountSettingsFragment__learn_more'))
        .fontSize(14)
        .fontColor($r('app.color.signal_colorPrimary'))
        .onClick(() => {
          if (learnTag === 'signal-login') {
            this.openLearnMore(LEARN_MORE_SIGNAL_LOGIN)
          } else {
            this.openLearnMore(LEARN_MORE_TWO_FACTOR)
          }
        })
    }
    .width('100%')
    .padding({
      left: $r('app.float.gutter'),
      right: $r('app.float.gutter'),
      top: 16,
      bottom: 16
    })
    .alignItems(VerticalAlign.Top)
    .justifyContent(FlexAlign.Start)
  }

  @Builder
  private settingsDivider() {
    Divider()
      .strokeWidth(1)
      .color('#ffb0b3b8')
      .margin({ top: 8, bottom: 8 })
  }

  @Builder
  private circledIcon(media: Resource) {
    Stack({ alignContent: Alignment.Center }) {
      Row()
        .width(40)
        .height(40)
        .borderRadius(20)
        .backgroundColor($r('app.color.signal_colorSurfaceVariant'))
      Image(media)
        .width(24)
        .height(24)
        .fillColor($r('app.color.signal_colorOnSurface'))
    }
    .margin({ right: 16 })
  }

  @Builder
  private setUpTwoFactorRow() {
    Row() {
      this.circledIcon($r('app.media.symbol_plus_24'))
      Column() {
        Text($r('app.string.AccountSettingsFragment__set_up'))
          .fontSize(16)
          .fontColor($r('app.color.signal_colorOnSurface'))
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
      Image($r('app.media.symbol_chevron_right_24'))
        .width(24)
        .height(24)
        .fillColor($r('app.color.signal_colorOnSurfaceVariant'))
    }
    .width('100%')
    .padding({
      left: $r('app.float.gutter'),
      right: $r('app.float.gutter'),
      top: 16,
      bottom: 16
    })
    .bindMenu(this.vm.arePasskeysSupported ? [
      {
        value: $r('app.string.AccountSettingsFragment__authenticator_app'),
        action: () => {
          this.vm.onAddTotpAppClicked(() => {
            this.pathStack.pushPathByName('TotpSetupPage', null)
          })
        }
      },
      {
        value: $r('app.string.AccountSettingsFragment__passkey'),
        action: () => {
          this.vm.onAddPasskeyClicked(() => {
            this.pathStack.pushPathByName('PasskeySetupPage', null)
          })
        }
      }
    ] : [
      {
        value: $r('app.string.AccountSettingsFragment__authenticator_app'),
        action: () => {
          this.vm.onAddTotpAppClicked(() => {
            this.pathStack.pushPathByName('TotpSetupPage', null)
          })
        }
      }
    ])
  }

  @Builder
  private twoFactorMethodRow(method: TwoFactorMethod) {
    Row() {
      if (method.kind === TwoFactorMethodKind.AUTHENTICATOR_APP) {
        this.circledIcon($r('app.media.symbol_device_phone_24'))
      } else if (method.kind === TwoFactorMethodKind.PASSKEY) {
        this.circledIcon($r('app.media.symbol_person_key_24'))
      } else {
        this.circledIcon($r('app.media.symbol_lock_24'))
      }
      Column() {
        Text(method.name ?? $r('app.string.AccountSettingsFragment__unknown'))
          .fontSize(16)
          .fontColor($r('app.color.signal_colorOnSurface'))
        Text(method.addedLabel !== null ? method.addedLabel! :
          this.kindLabel(method.kind))
          .fontSize(14)
          .fontColor($r('app.color.signal_colorOnSurfaceVariant'))
          .margin({ top: 2 })
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
      Image($r('app.media.symbol_more_vertical_24'))
        .width(24)
        .height(24)
        .fillColor($r('app.color.signal_colorOnSurface'))
        .bindMenu([
          {
            value: $r('app.string.AccountSettingsFragment__rename'),
            action: () => {
              const nameParams: TwoFactorNameEntryNavParams = { methodKey: method.key() }
              this.pathStack.pushPathByName('TwoFactorNameEntryPage', nameParams)
            }
          },
          {
            value: $r('app.string.AccountSettingsFragment__remove'),
            action: () => {
              this.vm.onRemoveMethodClicked(method)
            }
          }
        ])
    }
    .width('100%')
    .padding({
      left: $r('app.float.gutter'),
      right: $r('app.float.gutter'),
      top: 16,
      bottom: 16
    })
  }

  @Builder
  private signalLoginCard() {
    Row() {
      Image($r('app.media.image_signal_login_card_small'))
        .width(91)
        .height(52)
      Text($r('app.string.AccountSettingsFragment__account_and_recovery'))
        .fontSize(16)
        .layoutWeight(1)
        .margin({ left: 20, right: 20 })
      Image($r('app.media.symbol_chevron_right_24'))
        .width(24)
        .height(24)
        .fillColor($r('app.color.signal_colorOnSurfaceVariant'))
    }
    .width('100%')
    .padding({ left: 18, right: 18, top: 20, bottom: 20 })
    .borderRadius(18)
    .backgroundColor($r('app.color.signal_colorSurface2'))
    .alignItems(VerticalAlign.Center)
    .onClick(() => {
      // TODO(data-layer): biometrics before navigation.
      this.pathStack.pushPathByName('SettingsSignalLoginDetailsPage', null)
    })
  }

  @Builder
  private signalLoginBlock() {
    if (this.vm.signalLogin !== null) {
      this.sectionHeader($r('app.string.AccountSettingsFragment__signal_login'), true)
      Column() {
        this.signalLoginCard()
      }
      .width('100%')
      .padding({ left: 20, right: 20 })
      .alignItems(HorizontalAlign.Start)
      this.sectionFooter($r('app.string.AccountSettingsFragment__your_signal_login_is_used_to_recover'), 'signal-login')
      this.settingsDivider()
      this.sectionHeader($r('app.string.AccountSettingsFragment__two_factor_authentication'))
      this.setUpTwoFactorRow()
      if (this.vm.signalLogin.loadState === AccountSettingsLoadState.LOADING) {
        Row() {
          LoadingProgress().width(24).height(24)
        }
        .width('100%')
        .padding({ top: 24, bottom: 24 })
        .justifyContent(FlexAlign.Center)
      } else if (this.vm.signalLogin.loadState === AccountSettingsLoadState.NETWORK_FAILURE) {
        Text($r('app.string.AccountSettingsFragment__couldnt_load_your_two_factor_methods'))
          .fontSize(16)
          .fontColor($r('app.color.signal_colorOnSurfaceVariant'))
          .padding({
            left: $r('app.float.gutter'),
            right: $r('app.float.gutter'),
            top: 16,
            bottom: 16
          })
          .width('100%')
      } else {
        ForEach(this.vm.signalLogin.twoFactorMethods,
          (method: TwoFactorMethod) => {
            this.twoFactorMethodRow(method)
          },
          (method: TwoFactorMethod) => `${method.kind}|${method.id}|${method.name}|${method.addedLabel}`)
      }
      this.sectionFooter($r('app.string.AccountSettingsFragment__use_a_second_form_of_authentication'), 'two-factor')
      this.settingsDivider()
    }
  }

  @Builder
  private pinBlock() {
    if (!this.vm.isPhoneNumberless) {
      this.sectionHeader($r('app.string.preferences_app_protection__signal_pin'))
      Row() {
        Column() {
          Text(this.vm.modifyPinTitleIsChange() ?
            $r('app.string.preferences_app_protection__change_your_pin') :
            $r('app.string.preferences_app_protection__create_a_pin'))
            .fontSize(16)
            .fontColor($r('app.color.signal_colorOnSurface'))
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')
      .padding({ left: $r('app.float.gutter'), right: $r('app.float.gutter'), top: 16, bottom: 16 })
      .opacity(this.vm.isNotDeprecatedOrUnregistered() ? 1 : 0.38)
      .onClick(() => {
        if (this.vm.isNotDeprecatedOrUnregistered()) {
          const pinParams: CreateSvrPinNavParams = { isPinChange: this.vm.hasPin }
          this.pathStack.pushPathByName('CreateSvrPinPage', pinParams)
        }
      })
      Row() {
        Column() {
          Text($r('app.string.preferences_app_protection__pin_reminders'))
            .fontSize(16).fontColor($r('app.color.signal_colorOnSurface'))
          Text($r('app.string.AccountSettingsFragment__youll_be_asked_less_frequently'))
            .fontSize(14).fontColor($r('app.color.signal_colorOnSurfaceVariant')).margin({ top: 2 })
        }
        .layoutWeight(1).alignItems(HorizontalAlign.Start)
        Toggle({ type: ToggleType.Switch, isOn: this.vm.hasPin && this.vm.pinRemindersEnabled })
          .enabled(this.vm.hasPin && this.vm.isNotDeprecatedOrUnregistered())
          .onChange((isOn: boolean) => {
            this.vm.onPinRemindersToggled(isOn)
          })
      }
      .width('100%')
      .padding({ left: $r('app.float.gutter'), right: $r('app.float.gutter'), top: 16, bottom: 16 })
      .onClick(() => {
        if (this.vm.hasPin && this.vm.isNotDeprecatedOrUnregistered()) {
          this.vm.onPinRemindersToggled(!(this.vm.hasPin && this.vm.pinRemindersEnabled))
        }
      })
      Row() {
        Column() {
          Text($r('app.string.preferences_app_protection__registration_lock'))
            .fontSize(16).fontColor($r('app.color.signal_colorOnSurface'))
          Text($r('app.string.AccountSettingsFragment__require_your_signal_pin'))
            .fontSize(14).fontColor($r('app.color.signal_colorOnSurfaceVariant')).margin({ top: 2 })
        }
        .layoutWeight(1).alignItems(HorizontalAlign.Start)
        Toggle({ type: ToggleType.Switch, isOn: this.vm.registrationLockEnabled })
          .enabled(this.vm.hasPin && this.vm.isNotDeprecatedOrUnregistered())
          .onChange((isOn: boolean) => {
            this.vm.onRegistrationLockToggled(isOn)
          })
      }
      .width('100%')
      .padding({ left: $r('app.float.gutter'), right: $r('app.float.gutter'), top: 16, bottom: 16 })
      .onClick(() => {
        if (this.vm.hasPin && this.vm.isNotDeprecatedOrUnregistered()) {
          this.vm.onRegistrationLockToggled(!this.vm.registrationLockEnabled)
        }
      })
      Row() {
        Text($r('app.string.preferences__advanced_pin_settings'))
          .fontSize(16)
          .fontColor($r('app.color.signal_colorOnSurface'))
          .layoutWeight(1)
      }
      .width('100%')
      .padding({ left: $r('app.float.gutter'), right: $r('app.float.gutter'), top: 16, bottom: 16 })
      .opacity(this.vm.isNotDeprecatedOrUnregistered() ? 1 : 0.38)
      .onClick(() => {
        if (this.vm.isNotDeprecatedOrUnregistered()) {
          this.pathStack.pushPathByName('AdvancedPinSettingsPage', null)
        }
      })
      this.settingsDivider()
    }
  }

  @Builder
  private accountBlock() {
    this.sectionHeader($r('app.string.AccountSettingsFragment__account'))
    if (!this.vm.userUnregistered && !this.vm.isPhoneNumberless) {
      Row() {
        Text($r('app.string.AccountSettingsFragment__change_phone_number'))
          .fontSize(16).fontColor($r('app.color.signal_colorOnSurface')).layoutWeight(1)
      }
      .width('100%')
      .padding({ left: $r('app.float.gutter'), right: $r('app.float.gutter'), top: 16, bottom: 16 })
      .opacity(this.vm.isNotDeprecatedOrUnregistered() ? 1 : 0.38)
      .onClick(() => {
        if (this.vm.isNotDeprecatedOrUnregistered()) {
          this.pathStack.pushPathByName('ChangeNumberPage', null)
        }
      })
    }
    Row() {
      Column() {
        Text($r('app.string.preferences_chats__transfer_account'))
          .fontSize(16).fontColor($r('app.color.signal_colorOnSurface'))
        Text($r('app.string.preferences_chats__transfer_account_to_a_new_android_device'))
          .fontSize(14).fontColor($r('app.color.signal_colorOnSurfaceVariant')).margin({ top: 2 })
      }
      .layoutWeight(1).alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .padding({ left: $r('app.float.gutter'), right: $r('app.float.gutter'), top: 16, bottom: 16 })
    .opacity((this.vm.canTransferWhileUnregistered || this.vm.isNotDeprecatedOrUnregistered()) ? 1 : 0.38)
    .onClick(() => {
      if (this.vm.canTransferWhileUnregistered || this.vm.isNotDeprecatedOrUnregistered()) {
        this.pathStack.pushPathByName('OldDeviceTransferPage', null)
      }
    })
    Row() {
      Text($r('app.string.AccountSettingsFragment__request_account_data'))
        .fontSize(16).fontColor($r('app.color.signal_colorOnSurface')).layoutWeight(1)
    }
    .width('100%')
    .padding({ left: $r('app.float.gutter'), right: $r('app.float.gutter'), top: 16, bottom: 16 })
    .opacity(this.vm.isNotDeprecatedOrUnregistered() ? 1 : 0.38)
    .onClick(() => {
      if (this.vm.isNotDeprecatedOrUnregistered()) {
        this.pathStack.pushPathByName('ExportAccountDataPage', null)
      }
    })
    if (!this.vm.isNotDeprecatedOrUnregistered()) {
      if (this.vm.clientDeprecated) {
        Row() {
          Text($r('app.string.preferences_account_update_signal'))
            .fontSize(16).fontColor($r('app.color.signal_colorOnSurface')).layoutWeight(1)
        }
        .width('100%')
        .padding({ left: $r('app.float.gutter'), right: $r('app.float.gutter'), top: 16, bottom: 16 })
        .onClick(() => {
          // UNWIRED: AccountSettingsFragment.kt:230 — PlayStoreUtil.openPlayStoreOrOurApkDownloadPage
        })
      } else if (this.vm.userUnregistered) {
        Row() {
          Text($r('app.string.preferences_account_reregister'))
            .fontSize(16).fontColor($r('app.color.signal_colorOnSurface')).layoutWeight(1)
        }
        .width('100%')
        .padding({ left: $r('app.float.gutter'), right: $r('app.float.gutter'), top: 16, bottom: 16 })
        .onClick(() => {
          this.pathStack.pushPathByName('RegistrationPage', null)
        })
      }
      Row() {
        Text($r('app.string.preferences_account_delete_all_data'))
          .fontSize(16)
          .fontColor($r('app.color.signal_colorAlert'))
          .layoutWeight(1)
      }
      .width('100%')
      .padding({ left: $r('app.float.gutter'), right: $r('app.float.gutter'), top: 16, bottom: 16 })
      .onClick(() => {
        this.vm.onDeleteAllDataClicked()
      })
    }
    Row() {
      Text($r('app.string.preferences__delete_account'))
        .fontSize(16)
        .fontColor(this.vm.isNotDeprecatedOrUnregistered() ?
          $r('app.color.signal_colorAlert') : $r('app.color.signal_colorAlertDisabled'))
        .layoutWeight(1)
    }
    .width('100%')
    .padding({ left: $r('app.float.gutter'), right: $r('app.float.gutter'), top: 16, bottom: 16 })
    .opacity(this.vm.isNotDeprecatedOrUnregistered() ? 1 : 0.38)
    .onClick(() => {
      if (this.vm.isNotDeprecatedOrUnregistered()) {
        this.pathStack.pushPathByName('DeleteAccountPage', null)
      }
    })
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        Column() {
          Row() {
            Image($r('app.media.symbol_arrow_start_24'))
              .width(24)
              .height(24)
              .onClick(() => {
                this.navigateBack()
              })
            Text($r('app.string.AccountSettingsFragment__account'))
              .fontSize(20)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.signal_colorOnSurface'))
              .margin({ left: 16 })
              .layoutWeight(1)
          }
          .width('100%')
          .height(56)
          .padding({ left: 16, right: 16 })
          .alignItems(VerticalAlign.Center)

          Scroll() {
            Column() {
              this.signalLoginBlock()
              this.pinBlock()
              this.accountBlock()
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
          }
          .layoutWeight(1)
          .width('100%')
          .align(Alignment.TopStart)
        }
        .width('100%')
        .height('100%')
        .alignItems(HorizontalAlign.Start)

        AccountSettingsDialogLayer({
          vm: this.vm,
          onLearnMore: (url: string) => {
            this.openLearnMore(url)
          },
          onDismiss: () => {
            this.vm.dismissDialog()
          }
        })
      }
      .width('100%')
      .height('100%')
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.signal_colorSurface'))
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
    })
    .onBackPressed(() => {
      if (this.vm.dialogKind !== 'none') {
        this.vm.dismissDialog()
        return true
      }
      this.navigateBack()
      return true
    })
  }
}