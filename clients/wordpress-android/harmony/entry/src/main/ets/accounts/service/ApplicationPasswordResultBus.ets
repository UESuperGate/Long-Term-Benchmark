export class ApplicationPasswordResultBus {
  private static authorizationUrl: string = '';

  static setAuthorizationUrl(url: string): void {
    ApplicationPasswordResultBus.authorizationUrl = url;
  }

  static consumeAuthorizationUrl(): string {
    const value = ApplicationPasswordResultBus.authorizationUrl;
    ApplicationPasswordResultBus.authorizationUrl = '';
    return value;
  }
}