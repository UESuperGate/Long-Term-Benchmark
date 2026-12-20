// Ported from org.wikipedia.connectivity.ConnectionStateMonitor
// (r/50566-r-2026-02-04 / 6a085362ecf74ff69a3abf689038ba2882976c07).

export interface ConnectionCallback {
  onGoOnline(): void;
  onGoOffline(): void;
}

export interface ConnectionStateProbe {
  isInternetAvailable(): boolean;
  registerNetworkListener?(onAvailable: () => void, onLost: () => void): void | Promise<void>;
}

export interface ConnectionStateMonitorOptions {
  probe?: ConnectionStateProbe;
  now?: () => number;
  onEnqueueSavedPageSync?: () => void;
  onTelemetryToggle?: (online: boolean) => void;
}

const DEFAULT_PROBE: ConnectionStateProbe = {
  isInternetAvailable(): boolean {
    return true;
  },
};

export class ConnectionStateMonitor {
  static readonly ONLINE_CHECK_THRESHOLD_MILLIS: number = 60_000;

  private online: boolean = true;
  private prevOnline: boolean = true;
  private lastCheckedMillis: number = 0;
  private callbacks: ConnectionCallback[] = [];
  private networkCallbackRegistered: boolean = false;
  private readonly probe: ConnectionStateProbe;
  private readonly now: () => number;
  private readonly onEnqueueSavedPageSync?: () => void;
  private readonly onTelemetryToggle?: (online: boolean) => void;

  constructor(options: ConnectionStateMonitorOptions = {}) {
    this.probe = options.probe ?? DEFAULT_PROBE;
    this.now = options.now ?? (() => Date.now());
    this.onEnqueueSavedPageSync = options.onEnqueueSavedPageSync;
    this.onTelemetryToggle = options.onTelemetryToggle;
  }

  enable(): void {
    this.ensureNetworkCallbackRegistered();
    this.updateOnlineState(null);
  }

  isOnline(): boolean {
    if (this.now() - this.lastCheckedMillis > ConnectionStateMonitor.ONLINE_CHECK_THRESHOLD_MILLIS) {
      this.updateOnlineState(null);
      this.lastCheckedMillis = this.now();
    }
    return this.online;
  }

  registerCallback(callback: ConnectionCallback): void {
    this.ensureNetworkCallbackRegistered();
    this.callbacks.push(callback);
  }

  unregisterCallback(callback: ConnectionCallback): void {
    this.callbacks = this.callbacks.filter((item) => item !== callback);
  }

  callbackCount(): number {
    return this.callbacks.length;
  }

  onAvailable(): void {
    this.updateOnlineState(true);
  }

  onLost(): void {
    this.updateOnlineState(false);
  }

  private ensureNetworkCallbackRegistered(): void {
    if (this.networkCallbackRegistered) {
      return;
    }
    try {
      if (this.probe.registerNetworkListener) {
        const registration = this.probe.registerNetworkListener(
          () => this.onAvailable(),
          () => this.onLost()
        );
        // Native registration completes asynchronously. Permit the next enable
        // to retry a rejected registration instead of silently remaining inert.
        if (registration) registration.catch(() => { this.networkCallbackRegistered = false; });
      }
      this.networkCallbackRegistered = true;
    } catch (_err) {
      // Matches upstream fallback when platform connectivity service registration throws.
    }
  }

  private updateOnlineState(state: boolean | null): void {
    if (state !== null) {
      this.online = state;
      this.lastCheckedMillis = this.now();
    } else {
      try {
        this.online = this.probe.isInternetAvailable();
      } catch (_err) {
        // Matches upstream fallback: assume online until the next state update.
        this.online = true;
      }
    }

    if (this.onTelemetryToggle) {
      this.onTelemetryToggle(this.online);
    }

    if (this.online !== this.prevOnline) {
      const snapshot = this.callbacks.slice();
      if (this.online) {
        for (const cb of snapshot) {
          cb.onGoOnline();
        }
        if (this.onEnqueueSavedPageSync) {
          this.onEnqueueSavedPageSync();
        }
      } else {
        for (const cb of snapshot) {
          cb.onGoOffline();
        }
      }
      this.prevOnline = this.online;
    }
  }
}
