import { DonationReminderParams } from '../model/DonationReminderPage/DonationReminderParams'

@ObservedV2
export class DonationReminderPageViewModel {
  @Trace isFromSettings: boolean = false
  @Trace isLoading: boolean = false
  @Trace error: string = ''
  @Trace isDonationReminderEnabled: boolean = false
  @Trace selectedFrequency: number = 5
  @Trace selectedAmount: number = 1
  @Trace amountIsCustom: boolean = false
  @Trace customAmountText: string = ''
  @Trace customError: string = ''
  @Trace currencySymbol: string = '$'
  @Trace minimumAmount: number = 1
  @Trace maximumAmount: number = 1000
  @Trace amountPresets: number[] = [1, 3, 5]

  readonly frequencyPresets: number[] = [5, 10, 20]

  configure(params: DonationReminderParams): void {
    this.isFromSettings = params.fromSettings === true || params.isFromSettings === true
    this.isDonationReminderEnabled = params.userEnabled === true
    this.currencySymbol = params.currencySymbol ?? '$'
    this.minimumAmount = params.minimumAmount ?? 1
    this.maximumAmount = params.maximumAmount ?? 1000
    this.amountPresets = params.amountPresets?.slice(0, 3) ?? [1, 3, 5]
    this.selectedFrequency = params.selectedFrequency && params.selectedFrequency > 0 ? params.selectedFrequency : 5
    this.selectedAmount = params.selectedAmount && params.selectedAmount > 0 ? params.selectedAmount : this.amountPresets[0]
    this.amountIsCustom = !this.amountPresets.includes(this.selectedAmount)
    this.customAmountText = this.amountIsCustom ? String(this.selectedAmount) : ''
    this.customError = ''
    this.error = ''
    this.isLoading = false
  }

  selectFrequency(value: number): void {
    this.selectedFrequency = value
  }

  selectAmount(value: number): void {
    this.selectedAmount = value
    this.amountIsCustom = false
    this.customAmountText = ''
    this.customError = ''
  }

  setCustomAmount(text: string): void {
    this.amountIsCustom = true
    this.customAmountText = text
    const parsed = Number(text)
    if (text.trim().length === 0 || !Number.isFinite(parsed) || parsed < this.minimumAmount) {
      this.customError = 'min'
      return
    }
    if (parsed >= this.maximumAmount) {
      this.customError = 'max'
      return
    }
    this.customError = ''
    this.selectedAmount = parsed
  }

  selectCustomField(): void {
    this.amountIsCustom = true
    this.customAmountText = ''
    this.customError = ''
  }

  toggle(enabled: boolean): void {
    this.isDonationReminderEnabled = enabled
    // TODO(data-layer) Copy Prefs.donationReminderConfig.userEnabled and reset isReminderReady when enabled.
  }

  validate(): boolean {
    if (!this.amountIsCustom) return true
    this.setCustomAmount(this.customAmountText)
    return this.customError.length === 0
  }

  save(): void {
    if (!this.isFromSettings) this.isDonationReminderEnabled = true
    // TODO(data-layer) Persist donation amount, article frequency, and setup timestamp to Prefs.donationReminderConfig.
  }

  load(): void {
    // TODO(data-layer) Replace mock values with DonationConfigHelper.getConfig and Prefs.donationReminderConfig.
    this.error = ''
    this.isLoading = false
  }
}
