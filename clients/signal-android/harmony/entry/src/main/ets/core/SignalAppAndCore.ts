// Ported from org.thoughtcrime.securesms.{*, application_root, dependencies, events, util, window, color, fonts, animation} + core-ui/core-util
// Source boundary: Signal Android v7.40.2 (556bcda58ae65abbba75bf899a43666ba6d9d427).

export interface SignalColorPalette {
  surface: string;
  surfaceVariant: string;
  onSurface: string;
  accentBlue: string;
  ultramarine: string;
  errorRed: string;
}

export function signalPalette(dark: boolean): SignalColorPalette {
  if (dark) {
    return {
      surface: '#1B1C1F',
      surfaceVariant: '#2A2C30',
      onSurface: '#E2E2E6',
      accentBlue: '#B4C8FF',
      ultramarine: '#3A76F0',
      errorRed: '#F2B8B5',
    };
  }
  return {
    surface: '#FFFFFF',
    surfaceVariant: '#F5F7FB',
    onSurface: '#1B1B1D',
    accentBlue: '#2C6BED',
    ultramarine: '#3A76F0',
    errorRed: '#B3261E',
  };
}

export type SignalAppEventType = 'identity_ready' | 'conversation_updated' | 'group_updated' | 'network_changed' | 'pin_verified';

export interface SignalAppEvent {
  type: SignalAppEventType;
  detail: string;
  timestampMs: number;
}

export class SignalEventBus {
  private listeners: Map<SignalAppEventType, Set<(ev: SignalAppEvent) => void>> = new Map<SignalAppEventType, Set<(ev: SignalAppEvent) => void>>();

  subscribe(type: SignalAppEventType, fn: (ev: SignalAppEvent) => void): () => void {
    let set = this.listeners.get(type);
    if (!set) {
      set = new Set<(ev: SignalAppEvent) => void>();
      this.listeners.set(type, set);
    }
    set.add(fn);
    const mapRef = this.listeners;
    return () => {
      const s = mapRef.get(type);
      if (s) s.delete(fn);
    };
  }

  publish(type: SignalAppEventType, detail: string = '', timestampMs: number = Date.now()): void {
    const set = this.listeners.get(type);
    if (!set) return;
    const ev: SignalAppEvent = { type, detail, timestampMs };
    const snap: ((e: SignalAppEvent) => void)[] = [];
    set.forEach((fn: (e: SignalAppEvent) => void) => snap.push(fn));
    snap.forEach((fn: (e: SignalAppEvent) => void) => fn(ev));
  }
}

export interface WindowSecurityPolicy {
  screenSecurityEnabled: boolean;
  hideInRecents: boolean;
}

export function defaultWindowSecurityPolicy(): WindowSecurityPolicy {
  return { screenSecurityEnabled: true, hideInRecents: true };
}
