/*
 * Focused port of libraries/matrix/impl/{RustMatrixClient,RustMatrixClientFactory,RustClientSessionDelegate}.kt
 * (Element X Android v26.10.1) and appnav/session/MatrixSessionCache.kt.
 */
package io.element.android.libraries.matrix.impl

import io.element.android.libraries.matrix.api.ClientSessionDelegate
import io.element.android.libraries.matrix.api.FfiClient
import io.element.android.libraries.matrix.api.FfiClientBuilder
import io.element.android.libraries.matrix.api.MatrixClient
import io.element.android.libraries.matrix.api.MatrixClientProvider
import io.element.android.libraries.matrix.api.RoomId
import io.element.android.libraries.matrix.api.SessionData
import io.element.android.libraries.matrix.api.SessionId
import io.element.android.libraries.matrix.api.SessionStore

class RustMatrixClient(private val innerClient: FfiClient) : MatrixClient {
    override val sessionId = SessionId(innerClient.userId)
    override val roomListService = innerClient.roomListService
    override val sessionVerificationService = innerClient.sessionVerificationService
    override fun sendText(roomId: RoomId, body: String): Result<Unit> = innerClient.sendText(roomId, body)
}

/**
 * Receives the auth errors of the client it is bound to, and marks the session token as invalid
 * so that the app can show the signed out screen.
 */
class RustClientSessionDelegate(
    private val sessionStore: SessionStore,
) : ClientSessionDelegate {
    private var client: MatrixClient? = null

    fun bindClient(client: MatrixClient) {
        this.client = client
    }

    override fun didReceiveAuthError(isSoftLogout: Boolean) {
        val currentClient = client ?: return
        val existingData = sessionStore.getSession(currentClient.sessionId.value) ?: return
        sessionStore.updateData(existingData.copy(isTokenValid = false))
    }
}

class RustMatrixClientFactory(
    private val clientBuilder: FfiClientBuilder,
    private val sessionStore: SessionStore,
) {
    /**
     * Create a new [RustClientSessionDelegate]. Each client must have its own instance, since the delegate
     * keeps a reference to the client it handles the auth errors for.
     */
    private fun createSessionDelegate() = RustClientSessionDelegate(sessionStore)

    fun create(sessionData: SessionData): Result<MatrixClient> {
        // Use a dedicated delegate for this client, so that an auth error only affects this session
        val sessionDelegate = createSessionDelegate()
        return clientBuilder.build(sessionData.userId, sessionDelegate).map { ffiClient ->
            RustMatrixClient(ffiClient).also { sessionDelegate.bindClient(it) }
        }
    }
}

/** Keeps the clients of the restored sessions in memory. */
class MatrixSessionCache(
    private val sessionStore: SessionStore,
    private val matrixClientFactory: RustMatrixClientFactory,
) : MatrixClientProvider {
    private val clients = linkedMapOf<SessionId, MatrixClient>()

    val cachedSessionIds: List<SessionId> get() = clients.keys.toList()

    override fun getOrNull(sessionId: SessionId): MatrixClient? = clients[sessionId]

    override fun getOrRestore(sessionId: SessionId): Result<MatrixClient> {
        clients[sessionId]?.let { return Result.success(it) }
        val sessionData = sessionStore.getSession(sessionId.value)
            ?: return Result.failure(IllegalStateException("No session data for ${sessionId.value}"))
        if (!sessionData.isTokenValid) {
            return Result.failure(IllegalStateException("The token of ${sessionId.value} is not valid"))
        }
        return matrixClientFactory.create(sessionData).onSuccess { clients[sessionId] = it }
    }

    fun remove(sessionId: SessionId) {
        clients.remove(sessionId)
    }
}
