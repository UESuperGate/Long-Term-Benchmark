import { AppDependencies } from '../account/AppDependencies';
import { UsernameUtil } from './UsernameUtil';
import { StatusCodeError, Success } from '../transport/NetworkResult';

export enum FindByLookupOutcome {
  SUCCESS = 'SUCCESS',
  INVALID = 'INVALID',
  NOT_FOUND = 'NOT_FOUND',
  NETWORK_ERROR = 'NETWORK_ERROR',
}

export interface FindByLookupSuccess {
  outcome: FindByLookupOutcome.SUCCESS;
  recipientId: string;
}

export interface FindByLookupFailure {
  outcome: FindByLookupOutcome.INVALID | FindByLookupOutcome.NOT_FOUND | FindByLookupOutcome.NETWORK_ERROR;
}

export type FindByLookupResult = FindByLookupSuccess | FindByLookupFailure;

export class FindByLookup {
  static async lookupUsername(usernameInput: string): Promise<FindByLookupResult> {
    const trimmed = usernameInput.trim();
    if (!UsernameUtil.isValidUsernameForSearch(trimmed)) {
      return { outcome: FindByLookupOutcome.INVALID };
    }
    const username = UsernameUtil.normalizeForLookup(trimmed);
    const network = AppDependencies.getSignalServiceNetworkAccess();
    const encoded = encodeURIComponent(username);
    const url = `https://chat.signal.org/v1/accounts/username_hash/${encoded}`;
    const result = await network.getHttpClient().getText(url);
    if (result instanceof StatusCodeError) {
      if (result.code === 404) {
        return { outcome: FindByLookupOutcome.NOT_FOUND };
      }
      return { outcome: FindByLookupOutcome.NETWORK_ERROR };
    }
    if (!(result instanceof Success)) {
      return { outcome: FindByLookupOutcome.NETWORK_ERROR };
    }
    const body = result.result.trim();
    if (body.length === 0) {
      return { outcome: FindByLookupOutcome.NOT_FOUND };
    }
    const recipientId = `username:${username}`;
    return { outcome: FindByLookupOutcome.SUCCESS, recipientId };
  }

  static async lookupPhone(e164: string): Promise<FindByLookupResult> {
    const digits = e164.replace(/[^0-9+]/g, '');
    if (!digits.startsWith('+') || digits.length < 8) {
      return { outcome: FindByLookupOutcome.INVALID };
    }
    const recipientId = `phone:${digits}`;
    return { outcome: FindByLookupOutcome.SUCCESS, recipientId };
  }

  static buildE164(countryCode: number, nationalDigits: string): string {
    let national = nationalDigits;
    const prefix = countryCode.toString();
    if (national.startsWith(prefix)) {
      national = national.substring(prefix.length);
    }
    return `+${prefix}${national}`;
  }
}