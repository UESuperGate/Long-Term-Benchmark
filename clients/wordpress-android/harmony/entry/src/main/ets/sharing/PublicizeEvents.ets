import { PublicizeConnectAction } from './model/PublicizeModels';

export class PublicizeActionCompleted {
  success: boolean;
  action: PublicizeConnectAction;
  serviceId: string;
  reasonResId: number;

  constructor(success: boolean, action: PublicizeConnectAction, serviceId: string, reasonResId: number = 0) {
    this.success = success;
    this.action = action;
    this.serviceId = serviceId;
    this.reasonResId = reasonResId;
  }
}

export class PublicizeChooseAccountRequest {
  siteId: number;
  serviceId: string;
  connectionsJson: Record<string, Object>;

  constructor(siteId: number, serviceId: string, connectionsJson: Record<string, Object>) {
    this.siteId = siteId;
    this.serviceId = serviceId;
    this.connectionsJson = connectionsJson;
  }
}

type PublicizeListener = (event: PublicizeActionCompleted | PublicizeChooseAccountRequest) => void;

class PublicizeEventHubImpl {
  private listeners: PublicizeListener[] = [];

  subscribe(listener: PublicizeListener): void {
    this.listeners.push(listener);
  }

  unsubscribe(listener: PublicizeListener): void {
    const next: PublicizeListener[] = [];
    for (let i = 0; i < this.listeners.length; i++) {
      if (this.listeners[i] !== listener) {
        next.push(this.listeners[i]);
      }
    }
    this.listeners = next;
  }

  post(event: PublicizeActionCompleted | PublicizeChooseAccountRequest): void {
    for (let i = 0; i < this.listeners.length; i++) {
      this.listeners[i](event);
    }
  }
}

export const publicizeEventHub: PublicizeEventHubImpl = new PublicizeEventHubImpl();