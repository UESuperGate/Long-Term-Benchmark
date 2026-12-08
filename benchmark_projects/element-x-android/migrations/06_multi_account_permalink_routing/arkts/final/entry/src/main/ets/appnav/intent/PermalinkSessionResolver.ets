/*
 * ArkTS port of appnav/intent/PermalinkSessionResolver.kt (Element X Android v26.11.0, PR #7967).
 */
import {
  clientHasJoined, MatrixClient, MatrixClientProvider, RoomId, RoomIdOrAlias, RoomIdOrAliasKind,
  SessionId, UserId
} from '../../matrix/MatrixApi';

export interface PermalinkSessionResolver {
  resolveForRoom(roomIdOrAlias: RoomIdOrAlias, sessionIds: SessionId[]): SessionId | null;
  resolveForUser(userId: UserId, sessionIds: SessionId[]): SessionId | null;
}

export class DefaultPermalinkSessionResolver implements PermalinkSessionResolver {
  private matrixClientProvider: MatrixClientProvider;

  constructor(matrixClientProvider: MatrixClientProvider) {
    this.matrixClientProvider = matrixClientProvider;
  }

  resolveForRoom(roomIdOrAlias: RoomIdOrAlias, sessionIds: SessionId[]): SessionId | null {
    const clients = this.restoreClients(sessionIds);
    let roomId: RoomId | null = null;
    if (roomIdOrAlias.kind === RoomIdOrAliasKind.Id) {
      roomId = roomIdOrAlias.identifier;
    } else {
      for (let i = 0; i < clients.length; i++) {
        const res = clients[i].resolveRoomAlias(roomIdOrAlias.identifier);
        if (res.ok && res.value !== null) {
          roomId = res.value.roomId;
          break;
        }
      }
    }
    if (roomId === null) {
      return null;
    }
    for (let i = 0; i < clients.length; i++) {
      if (clientHasJoined(clients[i], roomId)) {
        return clients[i].sessionId;
      }
    }
    return null;
  }

  resolveForUser(userId: UserId, sessionIds: SessionId[]): SessionId | null {
    const clients = this.restoreClients(sessionIds);
    for (let i = 0; i < clients.length; i++) {
      const client = clients[i];
      const dm = client.findDM(userId);
      if (dm.ok && dm.roomId !== null && clientHasJoined(client, dm.roomId)) {
        return client.sessionId;
      }
    }
    return null;
  }

  private restoreClients(sessionIds: SessionId[]): MatrixClient[] {
    const clients: MatrixClient[] = [];
    for (let i = 0; i < sessionIds.length; i++) {
      const res = this.matrixClientProvider.getOrRestore(sessionIds[i]);
      if (res.client !== null) {
        clients.push(res.client);
      }
    }
    return clients;
  }
}
