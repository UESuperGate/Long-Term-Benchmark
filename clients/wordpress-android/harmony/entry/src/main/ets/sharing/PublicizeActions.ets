import { PublicizeApi } from './data/PublicizeApi';
import { publicizeStore } from './data/PublicizeStore';
import { FACEBOOK_SERVICE_ID, PublicizeConnectionModel } from './model/PublicizeModels';
import { PublicizeActionCompleted, PublicizeChooseAccountRequest, publicizeEventHub } from './PublicizeEvents';
import { AppLog } from '../support/logging/AppLog';
import { AppLogTag } from '../support/logging/AppLogTag';

export class PublicizeActions {
  static async disconnect(connection: PublicizeConnectionModel): Promise<void> {
    const snapshot = connection;
    publicizeStore.deleteConnection(connection.connectionId);
    try {
      await PublicizeApi.disconnectConnection(connection.siteId, connection.connectionId);
      publicizeEventHub.post(new PublicizeActionCompleted(true, 'DISCONNECT', connection.serviceId));
    } catch (e) {
      AppLog.e(AppLogTag.SUPPORT, String(e));
      publicizeStore.addOrUpdateConnection(snapshot);
      publicizeEventHub.post(new PublicizeActionCompleted(false, 'DISCONNECT', connection.serviceId));
    }
  }

  static async reconnect(connection: PublicizeConnectionModel): Promise<void> {
    const snapshot = connection;
    publicizeStore.deleteConnection(connection.connectionId);
    try {
      await PublicizeApi.disconnectConnection(connection.siteId, connection.connectionId);
      publicizeEventHub.post(new PublicizeActionCompleted(true, 'RECONNECT', connection.serviceId));
    } catch (e) {
      AppLog.e(AppLogTag.SUPPORT, String(e));
      publicizeStore.addOrUpdateConnection(snapshot);
      publicizeEventHub.post(new PublicizeActionCompleted(false, 'RECONNECT', connection.serviceId));
    }
  }

  static connect(siteId: number, serviceId: string, currentUserId: number): void {
    if (serviceId.length === 0) {
      publicizeEventHub.post(new PublicizeActionCompleted(false, 'CONNECT', serviceId));
      return;
    }
    PublicizeActions.connectStepOne(siteId, serviceId, currentUserId);
  }

  private static async connectStepOne(siteId: number, serviceId: string, currentUserId: number): Promise<void> {
    try {
      const json = await PublicizeApi.fetchKeyringConnections();
      const showChooser = PublicizeActions.shouldShowChooserDialog(siteId, serviceId, json);
      if (showChooser) {
        publicizeEventHub.post(new PublicizeChooseAccountRequest(siteId, serviceId, json));
        return;
      }
      const keyringId = PublicizeActions.parseServiceKeyringId(serviceId, currentUserId, json);
      await PublicizeActions.connectStepTwo(siteId, keyringId, serviceId, '');
    } catch (e) {
      AppLog.e(AppLogTag.SUPPORT, String(e));
      publicizeEventHub.post(new PublicizeActionCompleted(false, 'CONNECT', serviceId));
    }
  }

  static async connectStepTwo(siteId: number, keyringConnectionId: number, serviceId: string,
    externalUserId: string): Promise<void> {
    try {
      const externalId = serviceId === FACEBOOK_SERVICE_ID ? externalUserId : '';
      const connection = await PublicizeApi.createConnection(siteId, keyringConnectionId, externalId);
      publicizeStore.addOrUpdateConnection(connection);
      publicizeEventHub.post(new PublicizeActionCompleted(true, 'CONNECT', serviceId));
    } catch (e) {
      AppLog.e(AppLogTag.SUPPORT, String(e));
      publicizeEventHub.post(new PublicizeActionCompleted(false, 'CONNECT', serviceId));
    }
  }

  private static shouldShowChooserDialog(siteId: number, serviceId: string,
    jsonObject: Record<string, Object>): boolean {
    const list = jsonObject['connections'] as Object[] | undefined;
    if (list === undefined || list.length <= 0) {
      return false;
    }
    let facebookAccounts = 0;
    for (let i = 0; i < list.length; i++) {
      const row = list[i] as Record<string, Object>;
      const service = String(row['service'] ?? '');
      if (service !== serviceId) {
        continue;
      }
      facebookAccounts = facebookAccounts + 1;
    }
    return facebookAccounts > 1;
  }

  private static parseServiceKeyringId(serviceId: string, currentUserId: number,
    jsonObject: Record<string, Object>): number {
    const list = jsonObject['connections'] as Object[] | undefined;
    if (list === undefined) {
      return 0;
    }
    for (let i = 0; i < list.length; i++) {
      const row = list[i] as Record<string, Object>;
      if (String(row['service'] ?? '') === serviceId) {
        return Number(row['ID'] ?? 0);
      }
    }
    return 0;
  }
}