import { AppDependencies } from '../account/AppDependencies';
import { SignalStore } from '../preferences/SignalStore';
import { StatusCodeError, Success } from './NetworkResult';

export interface RecaptchaSubmitOutcome {
  clearState: boolean;
  success: boolean;
}

export class RateLimitChallengeSubmit {
  private static readonly CAPTCHA_URL = 'https://signalcaptchas.org/challenge/generate.html';
  private static readonly CHALLENGE_URL = 'https://chat.signal.org/v1/challenge';

  static captchaPageUrl(): string {
    return RateLimitChallengeSubmit.CAPTCHA_URL;
  }

  static markCaptchaViewed(): void {
    SignalStore.get().misc.setCaptchaLastViewedAt(Date.now());
  }

  static async submitCaptchaToken(captchaToken: string): Promise<RecaptchaSubmitOutcome> {
    const store = SignalStore.get();
    const challenge = store.rateLimit.getChallenge();
    if (challenge.length === 0) {
      store.rateLimit.clearAfterEmptyChallenge();
      return { clearState: true, success: false };
    }
    for (let attempt = 0; attempt < 3; attempt++) {
      const body = JSON.stringify({ type: 'captcha', token: challenge, captcha: captchaToken });
      const result = await AppDependencies.getSignalServiceNetworkAccess()
        .getHttpClient()
        .putJson(RateLimitChallengeSubmit.CHALLENGE_URL, body);
      if (result instanceof Success) {
        store.rateLimit.onProofAccepted();
        return { clearState: true, success: true };
      }
      if (result instanceof StatusCodeError) {
        if (result.code === 428 || result.code === 429) {
          break;
        }
        if (result.code >= 500) {
          continue;
        }
        store.rateLimit.onProofAccepted();
        return { clearState: true, success: false };
      }
      continue;
    }
    return { clearState: false, success: false };
  }
}