@ObservedV2
export class DomainRegistrationCheckoutWebViewPageViewModel {
  @Trace url: string = '';
  @Trace title: string = '';
  @Trace loading: boolean = false;
  @Trace failed: boolean = false;
  @Trace showClose: boolean = false;
  domain: string = '';
  email: string = '';
  completed: boolean = false;

  initialize(url: string, title: string, showClose: boolean, domain: string, email: string): void {
    this.url = url;
    this.title = title;
    this.showClose = showClose;
    this.domain = domain;
    this.email = email;
    this.loading = url.length > 0;
    this.failed = url.length === 0;
  }

  allowed(url: string): boolean {
    const match = url.match(/^https?:\/\/([^\/:?#]+)(?::\d+)?(\/[^?#]*)?/i);
    if (!match) { return false; }
    const host = match[1].toLowerCase();
    const path = match[2] ?? '/';
    if (host !== 'wordpress.com' && !host.endsWith('.wordpress.com')) { return false; }
    return path === '/jetpack-app' || /^\/plans/.test(path) || /^\/checkout/.test(path) ||
      /^\/automattic-domain-name-registration-agreement/.test(path) ||
      /^(?:\/(?:\w{2}-)?\w{2})?\/(?:tos|support)/.test(path);
  }

  isSuccess(url: string): boolean {
    const match = url.match(/^https?:\/\/([^\/:?#]+)(?::\d+)?(\/[^?#]*)?/i);
    if (!match) { return false; }
    const host = match[1].toLowerCase();
    return (host === 'wordpress.com' || host.endsWith('.wordpress.com')) &&
      (match[2] ?? '').startsWith('/checkout/thank-you/');
  }
}
