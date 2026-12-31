import { AppDependencies } from '../account/AppDependencies';
import { SignalDatabase } from '../persistence/SignalDatabase';
import { SignalStore } from './SignalStore';
import { Success } from '../transport/NetworkResult';

const SUBSCRIPTION_PATH = 'https://chat.signal.org/v1/subscription/';

export class InAppPaymentsRepository {
  private static observeTimer: number | undefined = undefined;
  private static paymentListener: (() => void) | undefined = undefined;

  static startObserving(listener: () => void): void {
    InAppPaymentsRepository.paymentListener = listener;
    if (InAppPaymentsRepository.observeTimer !== undefined) {
      clearInterval(InAppPaymentsRepository.observeTimer);
    }
    InAppPaymentsRepository.observeTimer = setInterval(() => {
      listener();
    }, 3000) as number;
  }

  static stopObserving(): void {
    if (InAppPaymentsRepository.observeTimer !== undefined) {
      clearInterval(InAppPaymentsRepository.observeTimer);
      InAppPaymentsRepository.observeTimer = undefined;
    }
    InAppPaymentsRepository.paymentListener = undefined;
  }

  static async queryDonationSubscription(): Promise<boolean | undefined> {
    const subscriberId = await SignalDatabase.get().inAppPayments.getDonationSubscriberId();
    if (subscriberId === undefined || subscriberId.length === 0) {
      return false;
    }
    if (AppDependencies.getSignalServiceNetworkAccess().isDeviceTransferBlockingNetworking()) {
      return undefined;
    }
    const url = `${SUBSCRIPTION_PATH}${subscriberId}`;
    const result = await AppDependencies.getSignalServiceNetworkAccess().getHttpClient().getText(url);
    if (result.isSuccess()) {
      const body = (result as Success<string>).result;
      const active = body.includes('"active":true') || body.includes('"active": true');
      const registered = SignalStore.get().account.isRegistered;
      return registered && (active || SignalStore.get().inAppPayments.hasPaymentMethodAvailable());
    }
    return undefined;
  }

  static consumeCompletedPayments(): string[] {
    const pending: string[] = [];
    if (SignalStore.get().inAppPayments.isLikelyASustainer()) {
      pending.push('thanks');
    }
    return pending;
  }
}