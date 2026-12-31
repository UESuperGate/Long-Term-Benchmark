import { SignalDatabase } from '../persistence/SignalDatabase';
import { PaymentRow } from '../persistence/SignalDatabaseTables';
import { SignalStore } from '../preferences/SignalStore';

export interface PaymentsHomeState {
  enabled: boolean;
  enclaveFailure: boolean;
  balanceDisplay: Resource | string;
  conversionDisplay: string;
  conversionLoading: boolean;
  recentActivity: PaymentRow[];
  canSend: boolean;
}

export class PaymentsHomeRepository {
  loadEnabled(): boolean {
    return SignalStore.get().payments.mobileCoinPaymentsEnabled();
  }

  loadEnclaveFailure(): boolean {
    return SignalStore.get().payments.enclaveFailure();
  }

  formatMobBalancePico(picoMob: number): string {
    if (picoMob <= 0) {
      return '0';
    }
    const mob = picoMob / 1_000_000_000_000;
    return mob.toFixed(4).replace(/\.?0+$/, '');
  }

  formatFiat(picoMob: number, rate: number, currency: string): string {
    if (rate <= 0 || picoMob <= 0) {
      return 'Currency conversion not available';
    }
    const mob = picoMob / 1_000_000_000_000;
    const fiat = mob * rate;
    return `${currency} ${fiat.toFixed(2)}`;
  }

  async listRecentActivity(limit: number = 4): Promise<PaymentRow[]> {
    return SignalDatabase.get().inAppPayments.listRecentPayments(limit);
  }

  async markAllPaymentsSeen(): Promise<void> {
    await SignalDatabase.get().inAppPayments.markAllSeen();
  }

  queueLedgerRefresh(): void {
    if (!this.loadEnabled()) {
      return;
    }
    const store = SignalStore.get();
    const current = store.payments.ledgerBalancePicoMob();
    store.payments.setLedgerBalancePicoMob(current);
  }

  async activatePayments(): Promise<'ok' | 'region' | 'network'> {
    const store = SignalStore.get();
    if (store.misc.isClientDeprecated()) {
      return 'region';
    }
    store.payments.setMobileCoinPaymentsEnabled(true);
    this.queueLedgerRefresh();
    return 'ok';
  }

  shouldPromptPaymentLock(enablePaymentLock: boolean): boolean {
    if (!enablePaymentLock) {
      return false;
    }
    const store = SignalStore.get();
    if (store.payments.paymentLockSkipCount() >= 2) {
      return false;
    }
    return Date.now() >= store.payments.paymentLockPromptAfterMs();
  }

  recordPaymentLockPromptDismissed(): void {
    const store = SignalStore.get();
    store.payments.incrementPaymentLockSkipCount();
    const thirtyDaysMs = 30 * 24 * 60 * 60 * 1000;
    store.payments.setPaymentLockPromptAfterMs(Date.now() + thirtyDaysMs);
  }

  recordPaymentLockPromptShown(): void {
    const thirtyDaysMs = 30 * 24 * 60 * 60 * 1000;
    SignalStore.get().payments.setPaymentLockPromptAfterMs(Date.now() + thirtyDaysMs);
  }

  deactivatePayments(): void {
    SignalStore.get().payments.setMobileCoinPaymentsEnabled(false);
  }
}