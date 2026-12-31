import { publicizeStore } from '../data/PublicizeStore';
import { AccountSessionStore } from '../../persistence/AccountSessionStore';
import { PublicizeConnectionModel } from '../model/PublicizeModels';

export class PublicizeWebViewAuthFields {
  log: string = '';
  pwd: string = '';
  redirect_to: string = '';
  authorization: string = '';

  toRecord(): Record<string, string> {
    const map: Record<string, string> = {
      'log': this.log,
      'pwd': this.pwd,
      'redirect_to': this.redirect_to
    };
    if (this.authorization.length > 0) {
      map['authorization'] = this.authorization;
    }
    return map;
  }
}

@ObservedV2
export class PublicizeWebViewPageViewModel {
  @Trace url: string = '';
  @Trace pageTitle: string = '';
  @Trace loading: boolean = true;
  @Trace progress: number = 0;

  onVerifySuccess: (serviceId: string, denied: boolean) => void = () => {};

  private serviceId: string = '';

  resolveAuthUrl(serviceId: string, connectionId: number): PublicizeWebViewAuthFields {
    this.serviceId = serviceId;
    const service = publicizeStore.getServiceById(serviceId);
    let target = service?.connectUrl ?? '';
    if (connectionId !== 0) {
      const connections = publicizeStore.getConnectionsForSite(0);
      for (let i = 0; i < connections.length; i++) {
        const c = connections[i];
        if (c.connectionId === connectionId) {
          target = c.refreshUrl.length > 0 ? c.refreshUrl : target;
        }
      }
    }
    this.url = target;
    const fields = new PublicizeWebViewAuthFields();
    fields.redirect_to = target;
    fields.log = '';
    AccountSessionStore.getAccountUserName().then((name: string) => {
      fields.log = name;
    });
    const token = AccountSessionStore.getAccessToken();
    if (token.length > 0) {
      fields.authorization = `Bearer ${token}`;
    }
    return fields;
  }

  onPageFinished(url: string): void {
    this.loading = false;
    if (!this.isVerifyUrl(url)) {
      return;
    }
    const denied = this.extractQuery(url, 'denied');
    this.onVerifySuccess(this.serviceId, denied.length > 0);
  }

  onProgress(percent: number): void {
    this.progress = percent;
    if (percent >= 100) {
      this.loading = false;
    }
  }

  private isVerifyUrl(url: string): boolean {
    try {
      const match = url.match(/^https?:\/\/([^/?#]+)([^?#]*)\??(.*)$/i);
      if (match === null) {
        return false;
      }
      const host = match[1];
      const path = match[2];
      const query = match[3];
      if (host !== 'public-api.wordpress.com') {
        return false;
      }
      if (!path.startsWith('/connect/')) {
        return false;
      }
      return query.includes('action=verify');
    } catch (_e) {
      return false;
    }
  }

  private extractQuery(url: string, key: string): string {
    const qIndex = url.indexOf('?');
    if (qIndex < 0) {
      return '';
    }
    const query = url.substring(qIndex + 1);
    const parts = query.split('&');
    for (let i = 0; i < parts.length; i++) {
      const pair = parts[i].split('=');
      if (pair[0] === key) {
        return decodeURIComponent(pair[1] ?? '');
      }
    }
    return '';
  }

  host(url: string): string {
    const match = url.match(/^https?:\/\/([^/?#]+)/i);
    return match ? match[1] : '';
  }
}