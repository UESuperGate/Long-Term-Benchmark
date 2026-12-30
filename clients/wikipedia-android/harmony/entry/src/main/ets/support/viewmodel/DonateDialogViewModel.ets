import { DonateDialogArgs } from '../model/DonateDialog/DonateDialogArgs'

@ObservedV2
export class DonateDialogViewModel {
  @Trace status: string = 'loading'
  @Trace campaignId: string = 'appmenu'
  @Trace fromDonationReminder: boolean = false
  @Trace fromDonationReminderWrapUp: boolean = false
  @Trace fromYiR: boolean = false
  @Trace donateAmount: number = 1
  @Trace donateAmountText: string = '$1.00'
  @Trace googlePayAvailable: boolean = true
  @Trace paymentError: string = ''

  initialize(args: DonateDialogArgs): void {
    this.status = 'loading'
    this.campaignId = args.campaignId ?? 'appmenu'
    this.fromDonationReminder = args.fromDonationReminder ?? false
    this.fromDonationReminderWrapUp = args.fromDonationReminderWrapUp ?? false
    this.fromYiR = args.fromYiR ?? false
    // TODO(data-layer): read donationReminderConfig and GooglePayComponent availability.
    this.donateAmount = args.donateAmount && args.donateAmount > 0 ? args.donateAmount : 1
    this.donateAmountText = args.donateAmountText ?? ('$' + this.donateAmount.toFixed(2))
    this.googlePayAvailable = args.googlePayAvailable ?? true
    this.paymentError = args.paymentError ?? ''
    this.status = this.paymentError ? 'error' : this.googlePayAvailable ? 'ready' : 'external'
  }

  activeInterface(): string {
    if (this.fromYiR) return 'wiki_yir'
    if (this.fromDonationReminder) return this.fromDonationReminderWrapUp ? 'reminder_recur_end' : 'reminder_milestone'
    return this.campaignId.length > 0 ? 'article_banner' : 'setting'
  }
}
