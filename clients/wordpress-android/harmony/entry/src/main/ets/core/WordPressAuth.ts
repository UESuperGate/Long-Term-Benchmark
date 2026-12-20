// Ported from org.wordpress.android.auth.* + viewmodel.accounts.*
// Source boundary: WordPress-Android 23.6 (08547658c58a).

import { normalizeBaseUrl } from './FluxCNetwork';

export type LoginStep = 'site_address' | 'selfhosted_credentials' | 'site_picker' | 'authenticated';

export interface LoginFlowState {
  step: LoginStep;
  siteAddress: string;
  username: string;
  errorMessage: string;
  isPrivateSelfHosted: boolean;
  siteCount: number;
}

export function isLoopbackOrPrivateHost(url: string): boolean {
  const lower = url.toLowerCase();
  return (
    lower.includes('127.0.0.1') ||
    lower.includes('localhost') ||
    lower.includes('10.0.2.2') ||
    /https?:\/\/192\.168\./.test(lower) ||
    /https?:\/\/10\./.test(lower)
  );
}

export class AccountAuthStateMachine {
  private state: LoginFlowState = {
    step: 'site_address',
    siteAddress: '',
    username: '',
    errorMessage: '',
    isPrivateSelfHosted: false,
    siteCount: 0,
  };

  snapshot(): LoginFlowState {
    return {
      step: this.state.step,
      siteAddress: this.state.siteAddress,
      username: this.state.username,
      errorMessage: this.state.errorMessage,
      isPrivateSelfHosted: this.state.isPrivateSelfHosted,
      siteCount: this.state.siteCount,
    };
  }

  submitSiteAddress(rawAddress: string): LoginFlowState {
    const normalized = normalizeBaseUrl(rawAddress);
    if (!normalized) {
      this.state.errorMessage = 'Enter a WordPress site address';
      return this.snapshot();
    }
    this.state.siteAddress = normalized;
    this.state.isPrivateSelfHosted = isLoopbackOrPrivateHost(normalized);
    this.state.errorMessage = '';
    this.state.step = 'selfhosted_credentials';
    return this.snapshot();
  }

  handleSiteInfoFallback(rawAddress: string): LoginFlowState {
    const normalized = normalizeBaseUrl(rawAddress);
    this.state.siteAddress = normalized;
    this.state.isPrivateSelfHosted = true;
    this.state.errorMessage = '';
    this.state.step = 'selfhosted_credentials';
    return this.snapshot();
  }

  completeAuthentication(username: string, siteCount: number): LoginFlowState {
    if (!username.trim() || siteCount <= 0) {
      this.state.errorMessage = 'No sites available for this account';
      return this.snapshot();
    }
    this.state.username = username.trim();
    this.state.siteCount = siteCount;
    this.state.errorMessage = '';
    this.state.step = siteCount > 1 ? 'site_picker' : 'authenticated';
    return this.snapshot();
  }

  reset(): LoginFlowState {
    this.state = {
      step: 'site_address',
      siteAddress: '',
      username: '',
      errorMessage: '',
      isPrivateSelfHosted: false,
      siteCount: 0,
    };
    return this.snapshot();
  }
}
