import { SignalHttpClient } from '../transport/SignalHttpClient';
import { AppDependencies } from '../account/AppDependencies';
import { SignalStore } from '../preferences/SignalStore';

const CONVERSIONS_PATH = 'https://chat.signal.org/v1/payments/conversions';
const MIN_REFRESH_INTERVAL_MS = 60_000;

export class CurrencyExchangeRepository {
  async refreshIfStale(force: boolean): Promise<'loaded' | 'error' | 'skipped'> {
    const store = SignalStore.get().payments;
    const last = store.lastExchangeRefreshMs();
    if (!force && Date.now() - last < MIN_REFRESH_INTERVAL_MS && store.cachedMobToUsdRate() > 0) {
      return 'skipped';
    }
    const client = new SignalHttpClient(AppDependencies.getAppVersion());
    const result = await client.getText(CONVERSIONS_PATH);
    if (!result.isSuccess()) {
      return 'error';
    }
    const body = result.getOrThrow();
    const rate = CurrencyExchangeRepository.parseMobUsdRate(body);
    if (rate <= 0) {
      return 'error';
    }
    store.setCachedMobToUsdRate(rate);
    store.setLastExchangeRefreshMs(Date.now());
    return 'loaded';
  }

  formatFiat(picoMob: number): string {
    const rate = SignalStore.get().payments.cachedMobToUsdRate();
    if (rate <= 0 || picoMob === 0) {
      return '';
    }
    const mob = picoMob / 1_000_000_000_000;
    const usd = mob * rate;
    const code = SignalStore.get().payments.liveCurrentCurrency();
    return `${usd.toFixed(2)} ${code}`;
  }

  private static parseMobUsdRate(body: string): number {
    try {
      const json = JSON.parse(body) as Record<string, Object>;
      const conversions = json['currencyConversions'] as Array<Record<string, Object>> | undefined;
      if (conversions === undefined) {
        return 0;
      }
      for (const entry of conversions) {
        if (`${entry['base']}` === 'MOB' && entry['usd'] !== undefined) {
          return Number.parseFloat(`${entry['usd']}`);
        }
      }
    } catch (_err) {
    }
    return 0;
  }
}