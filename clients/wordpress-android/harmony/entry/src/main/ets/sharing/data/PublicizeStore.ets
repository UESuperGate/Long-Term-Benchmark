import { PublicizeConnectionModel, PublicizeServiceModel } from '../model/PublicizeModels';

/** In-process PublicizeTable mirror until RdbStore tables land. */
class PublicizeStoreImpl {
  private services: PublicizeServiceModel[] = [];
  private connections: PublicizeConnectionModel[] = [];

  setServices(list: PublicizeServiceModel[]): void {
    this.services = list;
  }

  getServices(): PublicizeServiceModel[] {
    return this.services.slice();
  }

  getServiceById(serviceId: string): PublicizeServiceModel | undefined {
    for (let i = 0; i < this.services.length; i++) {
      if (this.services[i].id === serviceId) {
        return this.services[i];
      }
    }
    return undefined;
  }

  setConnections(list: PublicizeConnectionModel[]): void {
    this.connections = list;
  }

  getConnectionsForSiteUserService(siteId: number, userId: number, serviceId: string): PublicizeConnectionModel[] {
    const out: PublicizeConnectionModel[] = [];
    for (let i = 0; i < this.connections.length; i++) {
      const c = this.connections[i];
      if (c.siteId === siteId && c.userId === userId && c.serviceId === serviceId) {
        out.push(c);
      }
    }
    return out;
  }

  getConnectionsForSite(siteId: number): PublicizeConnectionModel[] {
    const out: PublicizeConnectionModel[] = [];
    for (let i = 0; i < this.connections.length; i++) {
      if (this.connections[i].siteId === siteId) {
        out.push(this.connections[i]);
      }
    }
    return out;
  }

  addOrUpdateConnection(connection: PublicizeConnectionModel): void {
    for (let i = 0; i < this.connections.length; i++) {
      if (this.connections[i].connectionId === connection.connectionId) {
        this.connections[i] = connection;
        return;
      }
    }
    this.connections.push(connection);
  }

  deleteConnection(connectionId: number): void {
    const next: PublicizeConnectionModel[] = [];
    for (let i = 0; i < this.connections.length; i++) {
      if (this.connections[i].connectionId !== connectionId) {
        next.push(this.connections[i]);
      }
    }
    this.connections = next;
  }
}

export const publicizeStore: PublicizeStoreImpl = new PublicizeStoreImpl();