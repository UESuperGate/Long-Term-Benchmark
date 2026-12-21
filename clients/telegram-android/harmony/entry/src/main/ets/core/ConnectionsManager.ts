import { MessagesStorage } from './MessagesStorage';

export interface ProxyEndpoint {
  host: string;
  port: number;
  healthy: boolean;
  pingMs: number;
}

export interface UnconfirmedAuthAlert {
  hash: string;
  device: string;
  location: string;
  expiresAtMs: number;
}

export class ConnectionsManager {
  private readonly storage: MessagesStorage;
  datacenterId: number = 2;
  proxies: ProxyEndpoint[] = [];
  activeProxyIndex: number = 0;
  proxyRotationEnabled: boolean = true;
  unconfirmedAuthAlerts: UnconfirmedAuthAlert[] = [];
  private contextEpoch: number = 1;
  private inflightOps: Set<string> = new Set<string>();
  private cancelledOps: Set<string> = new Set<string>();

  constructor(storage: MessagesStorage) {
    this.storage = storage;
    this.proxyRotationEnabled = this.storage.getBoolean('net', 'proxy_rotation', true);
  }

  currentEpoch(): number {
    return this.contextEpoch;
  }

  bumpEpoch(): number {
    this.contextEpoch += 1;
    return this.contextEpoch;
  }

  isEpochCurrent(capturedEpoch: number): boolean {
    return capturedEpoch === this.contextEpoch;
  }

  tryBeginInflight(opKey: string): boolean {
    if (this.inflightOps.has(opKey)) {
      return false;
    }
    this.inflightOps.add(opKey);
    this.cancelledOps.delete(opKey);
    return true;
  }

  endInflight(opKey: string): void {
    this.inflightOps.delete(opKey);
  }

  cancelOp(opKey: string): void {
    this.cancelledOps.add(opKey);
    this.inflightOps.delete(opKey);
  }

  isCancelled(opKey: string): boolean {
    return this.cancelledOps.has(opKey);
  }

  setProxyRotationEnabled(enabled: boolean): void {
    this.proxyRotationEnabled = enabled;
    this.storage.putBoolean('net', 'proxy_rotation', enabled);
  }

  rotateProxyIfNeeded(): string {
    if (this.proxies.length === 0) {
      return '';
    }
    if (!this.proxyRotationEnabled) {
      return this.proxies[this.activeProxyIndex].host;
    }
    for (let offset = 1; offset <= this.proxies.length; offset++) {
      const idx = (this.activeProxyIndex + offset) % this.proxies.length;
      if (this.proxies[idx].healthy) {
        this.activeProxyIndex = idx;
        return this.proxies[idx].host;
      }
    }
    return '';
  }

  queueUnconfirmedAuth(alert: UnconfirmedAuthAlert): void {
    this.unconfirmedAuthAlerts.push(alert);
  }

  resolveUnconfirmedAuth(hash: string, approve: boolean, shouldFail: boolean = false): boolean {
    if (shouldFail) {
      return false;
    }
    const next: UnconfirmedAuthAlert[] = [];
    let resolved = false;
    for (let i = 0; i < this.unconfirmedAuthAlerts.length; i++) {
      if (this.unconfirmedAuthAlerts[i].hash === hash) {
        resolved = true;
      } else {
        next.push(this.unconfirmedAuthAlerts[i]);
      }
    }
    this.unconfirmedAuthAlerts = next;
    return resolved && (approve || !approve);
  }

  pruneExpiredAuth(nowMs: number): void {
    const next: UnconfirmedAuthAlert[] = [];
    for (let i = 0; i < this.unconfirmedAuthAlerts.length; i++) {
      if (this.unconfirmedAuthAlerts[i].expiresAtMs > nowMs) {
        next.push(this.unconfirmedAuthAlerts[i]);
      }
    }
    this.unconfirmedAuthAlerts = next;
  }
}
