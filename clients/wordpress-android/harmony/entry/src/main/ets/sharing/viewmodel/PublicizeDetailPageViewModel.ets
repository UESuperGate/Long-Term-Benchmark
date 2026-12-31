import { publicizeStore } from '../data/PublicizeStore';
import { PublicizeConnectionModel, PublicizeServiceModel, TWITTER_SERVICE_ID } from '../model/PublicizeModels';
import { SelectedSiteStore } from '../../persistence/SelectedSiteStore';

@ObservedV2
export class PublicizeDetailPageViewModel {
  @Trace service: PublicizeServiceModel | undefined = undefined;
  @Trace connections: PublicizeConnectionModel[] = [];
  @Trace showConnectArea: boolean = true;
  @Trace showUnsupportedNotice: boolean = false;
  @Trace serviceMissing: boolean = false;

  onConnect: (service: PublicizeServiceModel) => void = () => {};
  onReconnect: (service: PublicizeServiceModel, connection: PublicizeConnectionModel) => void = () => {};
  onDisconnect: (connection: PublicizeConnectionModel) => void = () => {};
  onLearnMore: () => void = () => {};

  async load(serviceId: string, siteId: number): Promise<void> {
    const service = publicizeStore.getServiceById(serviceId);
    if (service === undefined) {
      this.serviceMissing = true;
      return;
    }
    this.service = service;
    const userId = await SelectedSiteStore.getCurrentUserId();
    this.connections = publicizeStore.getConnectionsForSiteUserService(siteId, userId, serviceId);
    const unsupportedTwitter = serviceId === TWITTER_SERVICE_ID && service.status !== 'ok';
    this.showUnsupportedNotice = unsupportedTwitter;
    const hideConnect = serviceId === 'google_plus' || unsupportedTwitter;
    this.showConnectArea = !hideConnect;
  }

  connectionButtonLabel(connection: PublicizeConnectionModel): string {
    if (connection.status === 'broken') {
      return 'Reconnect';
    }
    if (connection.status === 'must-disconnect' || connection.status !== 'ok' ||
      (this.service !== undefined && this.service.status !== 'ok')) {
      return 'Disconnect';
    }
    return 'Disconnect';
  }

  onConnectionAction(connection: PublicizeConnectionModel): void {
    if (this.service === undefined) {
      return;
    }
  const label = this.connectionButtonLabel(connection);
    if (label === 'Reconnect') {
      this.onReconnect(this.service, connection);
    } else {
      this.onDisconnect(connection);
    }
  }

  onPrimaryConnectClick(): void {
    if (this.service !== undefined) {
      this.onConnect(this.service);
    }
  }
}