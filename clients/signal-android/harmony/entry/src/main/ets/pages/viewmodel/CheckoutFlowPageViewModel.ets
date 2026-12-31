import {
  DonationBoostTier,
  GiftPriceTier,
  InAppDonations,
  InAppPaymentType,
} from '../../payments/InAppDonations';

@ObservedV2
export class CheckoutFlowPageViewModel {
  @Trace giftFlow: boolean = false
  @Trace recurring: boolean = false
  @Trace currency: string = 'USD'
  @Trace loading: boolean = true
  @Trace loadFailed: boolean = false
  @Trace boostTiers: DonationBoostTier[] = []
  @Trace subscriptionTiers: DonationBoostTier[] = []
  @Trace giftTiers: GiftPriceTier[] = []
  @Trace selectedBoostId: string = ''
  @Trace selectedGiftId: string = ''
  @Trace customAmountCents: number = 0
  @Trace customAmountError: boolean = false
  @Trace continueEnabled: boolean = false

  init(paymentType: string | undefined): void {
    this.giftFlow = paymentType === InAppPaymentType.ONE_TIME_GIFT;
    this.recurring = paymentType === InAppPaymentType.RECURRING_DONATION;
    this.refresh();
  }

  refresh(): void {
    this.loading = true;
    this.loadFailed = false;
    this.currency = InAppDonations.currentCurrency();
    try {
      this.boostTiers = InAppDonations.loadBoostTiers(this.currency);
      this.subscriptionTiers = InAppDonations.loadSubscriptionTiers(this.currency);
      this.giftTiers = InAppDonations.loadGiftTiers(this.currency);
      if (!this.giftFlow && this.boostTiers.length > 0) {
        this.selectedBoostId = this.boostTiers[0].id;
      }
      if (this.giftFlow && this.giftTiers.length > 0) {
        this.selectedGiftId = this.giftTiers[0].id;
      }
      this.loading = false;
      this.updateContinueState();
    } catch (_e) {
      this.loading = false;
      this.loadFailed = true;
    }
  }

  toggleDonationType(recurring: boolean): void {
    this.recurring = recurring;
    this.updateContinueState();
  }

  selectBoost(id: string): void {
    this.selectedBoostId = id;
    this.customAmountCents = 0;
    this.customAmountError = false;
    this.updateContinueState();
  }

  selectGift(id: string): void {
    this.selectedGiftId = id;
    this.updateContinueState();
  }

  onCustomAmountCents(cents: number): void {
    this.customAmountCents = cents;
    this.selectedBoostId = '';
    this.customAmountError = cents > 0 && cents < 100;
    this.updateContinueState();
  }

  private updateContinueState(): void {
    if (!InAppDonations.hasAtLeastOnePaymentMethodAvailable()) {
      this.continueEnabled = false;
      return;
    }
    if (this.giftFlow) {
      this.continueEnabled = this.selectedGiftId.length > 0 && !this.loading;
      return;
    }
    const hasPreset = this.selectedBoostId.length > 0;
    const hasCustom = this.customAmountCents >= 100;
    this.continueEnabled = !this.loading && (hasPreset || hasCustom) && !this.customAmountError;
  }
}