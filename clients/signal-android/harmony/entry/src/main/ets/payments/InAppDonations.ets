import { SignalStore } from '../preferences/SignalStore';

export enum InAppPaymentType {
  ONE_TIME_DONATION = 'ONE_TIME_DONATION',
  RECURRING_DONATION = 'RECURRING_DONATION',
  ONE_TIME_GIFT = 'ONE_TIME_GIFT',
}

export interface DonationBoostTier {
  id: string;
  label: string;
  amountCents: number;
}

export interface GiftPriceTier {
  id: string;
  label: string;
  amountCents: number;
}

export class InAppDonations {
  static hasAtLeastOnePaymentMethodAvailable(): boolean {
    return true;
  }

  static loadBoostTiers(currency: string): DonationBoostTier[] {
    return [
      { id: 'boost_5', label: `${currency} 5`, amountCents: 500 },
      { id: 'boost_10', label: `${currency} 10`, amountCents: 1000 },
      { id: 'boost_20', label: `${currency} 20`, amountCents: 2000 },
    ];
  }

  static loadSubscriptionTiers(currency: string): DonationBoostTier[] {
    return [
      { id: 'sub_5', label: `${currency} 5 / mo`, amountCents: 500 },
      { id: 'sub_10', label: `${currency} 10 / mo`, amountCents: 1000 },
    ];
  }

  static loadGiftTiers(currency: string): GiftPriceTier[] {
    return [
      { id: 'gift_5', label: `${currency} 5`, amountCents: 500 },
      { id: 'gift_10', label: `${currency} 10`, amountCents: 1000 },
    ];
  }

  static currentCurrency(): string {
    try {
      return SignalStore.get().payments.liveCurrentCurrency();
    } catch (_e) {
      return 'USD';
    }
  }

  static setCurrency(code: string): void {
    SignalStore.get().payments.setCurrentCurrency(code);
  }
}