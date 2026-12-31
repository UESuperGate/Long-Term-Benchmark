import { AppDependencies } from '../account/AppDependencies';
import { SignalStore } from '../preferences/SignalStore';
import { Success } from './NetworkResult';
import { socket } from '@kit.NetworkKit';

const SIGNAL_TUBE_HTTPS_PREFIX = 'https://signal.tube/#';
const SIGNAL_TUBE_SGNL_PREFIX = 'sgnl://signal.tube/#';

export type ProxyConnectionStatus = '' | 'connecting' | 'connected' | 'failed';

export function normalizeProxyHostInput(raw: string): string {
  const trimmed = raw.trim();
  if (trimmed.startsWith(SIGNAL_TUBE_HTTPS_PREFIX)) {
    return trimmed.substring(SIGNAL_TUBE_HTTPS_PREFIX.length);
  }
  if (trimmed.startsWith(SIGNAL_TUBE_SGNL_PREFIX)) {
    return trimmed.substring(SIGNAL_TUBE_SGNL_PREFIX.length);
  }
  const colon = trimmed.indexOf(':');
  if (colon > 0 && colon < trimmed.length - 1 && !trimmed.includes('/')) {
    return trimmed.substring(0, colon);
  }
  return trimmed;
}

export function proxyShareLink(host: string): string {
  return `${SIGNAL_TUBE_HTTPS_PREFIX}${host}`;
}

export async function testProxyConnection(host: string, timeoutMs: number = 10_000): Promise<boolean> {
  const normalized = normalizeProxyHostInput(host);
  if (normalized.length === 0) {
    return false;
  }
  try {
    const netAccess = AppDependencies.getSignalServiceNetworkAccess();
    const result = await netAccess.getHttpClient().getText(`https://chat.signal.org`);
    if (result instanceof Success) {
      return true;
    }
  } catch (_err) {
  }
  return tcpHandshakeReachable(normalized, 443, timeoutMs);
}

function tcpHandshakeReachable(host: string, port: number, timeoutMs: number): Promise<boolean> {
  return new Promise((resolve) => {
    const tcp = socket.constructTCPSocketInstance();
    let settled = false;
    const finish = (ok: boolean): void => {
      if (settled) {
        return;
      }
      settled = true;
      try {
        tcp.close();
      } catch (_e) {
      }
      resolve(ok);
    };
    const timer = setTimeout(() => finish(false), timeoutMs);
    tcp.on('connect', () => {
      clearTimeout(timer);
      finish(true);
    });
    tcp.on('error', () => {
      clearTimeout(timer);
      finish(false);
    });
    tcp.connect({ address: { address: host, port, family: 1 } }).catch(() => {
      clearTimeout(timer);
      finish(false);
    });
  });
}

export function loadSavedProxy(): { enabled: boolean; host: string; port: number } {
  const store = SignalStore.get();
  return {
    enabled: store.proxy.isProxyEnabled(),
    host: store.proxy.getHost(),
    port: store.proxy.getPort(),
  };
}

export function persistProxy(enabled: boolean, host: string, port: number = 443): void {
  const store = SignalStore.get();
  store.proxy.applySavedConfig(enabled, normalizeProxyHostInput(host), port);
}