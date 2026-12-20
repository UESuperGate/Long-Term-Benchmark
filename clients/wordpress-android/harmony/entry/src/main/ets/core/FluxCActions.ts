// Ported from org.wordpress.android.fluxc.{Dispatcher, action.*, module.*}
// Source boundary: WordPress-Android 23.6 (08547658c58a) + FluxC 2.53.0.

export type FluxCDomain =
  | 'ACCOUNT'
  | 'SITE'
  | 'POST'
  | 'PAGE'
  | 'MEDIA'
  | 'COMMENT'
  | 'TAXONOMY'
  | 'THEME'
  | 'STATS'
  | 'NOTIFICATION';

export interface FluxCError {
  type: string;
  message: string;
  statusCode?: number;
}

export interface FluxCAction {
  domain: FluxCDomain;
  type: string;
  payloadJson: string;
  error?: FluxCError;
  timestampMs: number;
}

export interface FluxCChangedEvent {
  domain: FluxCDomain;
  causeOfChange: string;
  isError: boolean;
  error?: FluxCError;
  affectedIds: string[];
}

export type FluxCListener = (action: FluxCAction) => void;
export type FluxCEventListener = (event: FluxCChangedEvent) => void;

export interface FluxCModuleDescriptor {
  name: string;
  domain: FluxCDomain;
  initialized: boolean;
}

export class FluxCDispatcher {
  private actionListeners: Map<FluxCDomain, Set<FluxCListener>> = new Map<FluxCDomain, Set<FluxCListener>>();
  private eventListeners: Map<FluxCDomain, Set<FluxCEventListener>> = new Map<FluxCDomain, Set<FluxCEventListener>>();
  private modules: Map<string, FluxCModuleDescriptor> = new Map<string, FluxCModuleDescriptor>();
  private dispatchedLog: FluxCAction[] = [];

  registerModule(name: string, domain: FluxCDomain): FluxCModuleDescriptor {
    const desc: FluxCModuleDescriptor = { name, domain, initialized: true };
    this.modules.set(name, desc);
    return desc;
  }

  registeredModules(): FluxCModuleDescriptor[] {
    const out: FluxCModuleDescriptor[] = [];
    this.modules.forEach((value: FluxCModuleDescriptor) => out.push(value));
    return out;
  }

  subscribeAction(domain: FluxCDomain, listener: FluxCListener): () => void {
    let set = this.actionListeners.get(domain);
    if (!set) {
      set = new Set<FluxCListener>();
      this.actionListeners.set(domain, set);
    }
    set.add(listener);
    const mapRef = this.actionListeners;
    return () => {
      const current = mapRef.get(domain);
      if (current) {
        current.delete(listener);
      }
    };
  }

  subscribeEvent(domain: FluxCDomain, listener: FluxCEventListener): () => void {
    let set = this.eventListeners.get(domain);
    if (!set) {
      set = new Set<FluxCEventListener>();
      this.eventListeners.set(domain, set);
    }
    set.add(listener);
    const mapRef = this.eventListeners;
    return () => {
      const current = mapRef.get(domain);
      if (current) {
        current.delete(listener);
      }
    };
  }

  dispatch(action: FluxCAction): void {
    this.dispatchedLog.push(action);
    if (this.dispatchedLog.length > 100) {
      this.dispatchedLog.shift();
    }
    const listeners = this.actionListeners.get(action.domain);
    if (!listeners) {
      return;
    }
    const snapshot: FluxCListener[] = [];
    listeners.forEach((fn: FluxCListener) => snapshot.push(fn));
    snapshot.forEach((fn: FluxCListener) => fn(action));
  }

  emitChange(event: FluxCChangedEvent): void {
    const listeners = this.eventListeners.get(event.domain);
    if (!listeners) {
      return;
    }
    const snapshot: FluxCEventListener[] = [];
    listeners.forEach((fn: FluxCEventListener) => snapshot.push(fn));
    snapshot.forEach((fn: FluxCEventListener) => fn(event));
  }

  recentActions(): FluxCAction[] {
    return this.dispatchedLog.slice();
  }
}

export const fluxCDispatcher: FluxCDispatcher = new FluxCDispatcher();
