/*
 * Focused port of features/share/{api,impl} (Element X Android v26.10.1): ShareIntentData (plain text only),
 * ShareEntryPoint callback, ShareDataSender, ShareState, ShareResult, ShareEvent, SharePresenter.
 */
package io.element.android.features.share

import io.element.android.libraries.matrix.api.MatrixClient
import io.element.android.libraries.matrix.api.MatrixClientProvider
import io.element.android.libraries.matrix.api.RoomId
import io.element.android.libraries.matrix.api.SessionId

/** Content received from another application. */
data class ShareIntentData(val text: String)

sealed interface AsyncAction<out T> {
    data object Uninitialized : AsyncAction<Nothing>
    data object Loading : AsyncAction<Nothing>
    data class Failure(val error: Throwable) : AsyncAction<Nothing>
    data class Success<T>(val data: T) : AsyncAction<T>
}

/** ShareEntryPoint.Callback */
interface ShareCallback {
    /** Called when the data has been shared, with the session which has been used, which can be different from the current one. */
    fun onDone(sessionId: SessionId, roomIds: List<RoomId>)

    /** Called when the user cancels the share. */
    fun onCancel()

    /** Called when the user has selected an account whose session is not verified. It must be verified before sharing. */
    fun onSessionVerificationRequired(sessionId: SessionId)
}

sealed interface ShareEvent {
    data object ClearError : ShareEvent
}

/** The result of a successful share, with the session which has been used. */
data class ShareResult(val sessionId: SessionId, val roomIds: List<RoomId>)

data class ShareState(val shareAction: AsyncAction<ShareResult>)

/** Sends the shared data to rooms of any session. */
class ShareDataSender {
    fun send(client: MatrixClient, shareIntentData: ShareIntentData, roomIds: List<RoomId>): Result<Unit> {
        val result = roomIds
            .map { roomId -> client.sendText(roomId, shareIntentData.text).isSuccess }
            .all { it }
        return if (result) Result.success(Unit) else Result.failure(IllegalStateException("Failed to handle incoming share intent"))
    }
}

class SharePresenter(
    private val shareIntentData: ShareIntentData,
    private val matrixClientProvider: MatrixClientProvider,
    private val shareDataSender: ShareDataSender,
) {
    private var shareActionState: AsyncAction<ShareResult> = AsyncAction.Uninitialized

    val state: ShareState get() = ShareState(shareActionState)

    /** Share the data to the rooms with [roomIds], which belong to the session [sessionId]. It can be another session than the current one. */
    fun onRoomSelected(sessionId: SessionId, roomIds: List<RoomId>) {
        if (shareActionState is AsyncAction.Loading) return
        shareActionState = AsyncAction.Loading
        shareActionState = runCatching {
            val client = matrixClientProvider.getOrRestore(sessionId).getOrThrow()
            shareDataSender.send(client, shareIntentData, roomIds).getOrThrow()
            ShareResult(sessionId = sessionId, roomIds = roomIds)
        }.fold(onSuccess = { AsyncAction.Success(it) }, onFailure = { AsyncAction.Failure(it) })
    }

    fun handleEvent(event: ShareEvent) {
        when (event) {
            ShareEvent.ClearError -> shareActionState = AsyncAction.Uninitialized
        }
    }
}
