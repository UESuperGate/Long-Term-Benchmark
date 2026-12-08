/*
 * Focused port of appnav/intent/PermalinkSessionResolver.kt (Element X Android v26.11.0, PR #7967).
 */
package io.element.android.appnav.intent

import io.element.android.libraries.matrix.api.MatrixClient
import io.element.android.libraries.matrix.api.MatrixClientProvider
import io.element.android.libraries.matrix.api.RoomIdOrAlias
import io.element.android.libraries.matrix.api.SessionId
import io.element.android.libraries.matrix.api.UserId
import io.element.android.libraries.matrix.api.hasJoined

interface PermalinkSessionResolver {
    fun resolveForRoom(roomIdOrAlias: RoomIdOrAlias, sessionIds: List<SessionId>): SessionId?
    fun resolveForUser(userId: UserId, sessionIds: List<SessionId>): SessionId?
}

class DefaultPermalinkSessionResolver(
    private val matrixClientProvider: MatrixClientProvider,
) : PermalinkSessionResolver {
    override fun resolveForRoom(roomIdOrAlias: RoomIdOrAlias, sessionIds: List<SessionId>): SessionId? {
        val clients = restoreClients(sessionIds)
        val roomId = when (roomIdOrAlias) {
            is RoomIdOrAlias.Id -> roomIdOrAlias.roomId
            is RoomIdOrAlias.Alias -> clients.firstNotNullOfOrNull { client ->
                client.resolveRoomAlias(roomIdOrAlias.roomAlias).getOrNull()?.roomId
            }
        }
        if (roomId == null) {
            return null
        }
        return clients
            .firstOrNull { client -> client.hasJoined(roomId) }
            ?.sessionId
    }

    override fun resolveForUser(userId: UserId, sessionIds: List<SessionId>): SessionId? {
        return restoreClients(sessionIds)
            .firstOrNull { client ->
                val dmRoomId = client.findDM(userId).getOrNull()
                dmRoomId != null && client.hasJoined(dmRoomId)
            }
            ?.sessionId
    }

    private fun restoreClients(sessionIds: List<SessionId>): List<MatrixClient> {
        return sessionIds.mapNotNull { sessionId ->
            matrixClientProvider.getOrRestore(sessionId).getOrNull()
        }
    }
}
