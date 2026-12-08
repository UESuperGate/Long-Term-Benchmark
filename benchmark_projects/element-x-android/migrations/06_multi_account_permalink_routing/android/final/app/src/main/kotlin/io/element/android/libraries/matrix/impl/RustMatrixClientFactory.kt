/*
 * Focused port of libraries/matrix/impl/RustMatrixClientFactory.kt and MatrixSessionCache.
 */
package io.element.android.libraries.matrix.impl

import io.element.android.libraries.matrix.api.ClientSessionDelegate
import io.element.android.libraries.matrix.api.FfiClient
import io.element.android.libraries.matrix.api.FfiClientBuilder
import io.element.android.libraries.matrix.api.MatrixClient
import io.element.android.libraries.matrix.api.MatrixClientProvider
import io.element.android.libraries.matrix.api.MatrixUser
import io.element.android.libraries.matrix.api.ResolvedRoomAlias
import io.element.android.libraries.matrix.api.RoomAlias
import io.element.android.libraries.matrix.api.RoomId
import io.element.android.libraries.matrix.api.RoomInfo
import io.element.android.libraries.matrix.api.SessionId
import io.element.android.libraries.matrix.api.SessionStore
import io.element.android.libraries.matrix.api.UserId

class RustMatrixClient(
    override val sessionId: SessionId,
    private val ffiClient: FfiClient,
    private val sessionStore: SessionStore,
) : MatrixClient {
    override val userProfile: MatrixUser
        get() = ffiClient.userProfile

    override fun getRoomInfo(roomId: RoomId): Result<RoomInfo?> = ffiClient.getRoomInfo(roomId)

    override fun resolveRoomAlias(roomAlias: RoomAlias): Result<ResolvedRoomAlias?> =
        ffiClient.resolveRoomAlias(roomAlias)

    override fun findDM(userId: UserId): Result<RoomId?> = ffiClient.findDM(userId)

    override fun addProfileListener(listener: (MatrixUser) -> Unit) = ffiClient.addProfileListener(listener)

    override fun logout(userInitiated: Boolean, ignoreSdkError: Boolean) {
        ffiClient.logout(userInitiated)
        if (userInitiated) {
            sessionStore.removeSession(sessionId.value)
        }
    }
}

class RustMatrixClientFactory(
    private val ffiClientBuilder: FfiClientBuilder,
    private val sessionStore: SessionStore,
) {
    fun restore(sessionId: SessionId): Result<MatrixClient> {
        val delegate = object : ClientSessionDelegate {
            override fun didReceiveAuthError(isSoftLogout: Boolean) {
                val existing = sessionStore.getSession(sessionId.value) ?: return
                sessionStore.updateData(existing.copy(isTokenValid = false))
            }
        }
        return ffiClientBuilder.build(sessionId.value, delegate)
            .map { ffi -> RustMatrixClient(sessionId, ffi, sessionStore) }
    }
}

class MatrixSessionCache(
    private val sessionStore: SessionStore,
    private val clientFactory: RustMatrixClientFactory,
) : MatrixClientProvider {
    private val clients = linkedMapOf<SessionId, MatrixClient>()

    val cachedSessionIds: List<SessionId>
        get() = clients.keys.toList()

    override fun getOrNull(sessionId: SessionId): MatrixClient? = clients[sessionId]

    override fun getOrRestore(sessionId: SessionId): Result<MatrixClient> {
        clients[sessionId]?.let { return Result.success(it) }
        val session = sessionStore.getSession(sessionId.value)
            ?: return Result.failure(IllegalStateException("Unknown session ${sessionId.value}"))
        if (!session.isTokenValid) {
            return Result.failure(IllegalStateException("Invalid token for ${sessionId.value}"))
        }
        return clientFactory.restore(sessionId).onSuccess { client ->
            clients[sessionId] = client
        }
    }

    fun remove(sessionId: SessionId) {
        clients.remove(sessionId)
    }

    fun removeAll() {
        clients.clear()
    }
}
