import { SignalHttpClient } from './SignalHttpClient';

export class SignalServiceNetworkAccess {
  private readonly httpClient: SignalHttpClient;

  constructor(appVersion: string) {
    this.httpClient = new SignalHttpClient(appVersion);
  }

  getHttpClient(): SignalHttpClient {
    return this.httpClient;
  }

  isDeviceTransferBlockingNetworking(): boolean {
    return false;
  }
}