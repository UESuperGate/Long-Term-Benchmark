/*
 * Focused port of features/share/{api,impl} (Element X Android v26.09.4): ShareIntentData (plain text only),
 * ShareEntryPoint callback, ShareState, ShareEvent, SharePresenter.
 */
package io.element.android.features.share

import io.element.android.libraries.matrix.api.MatrixClient
import io.element.android.libraries.matrix.api.RoomId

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
    fun onDone(roomIds: List<RoomId>)
}

sealed interface ShareEvent {
    data object ClearError : ShareEvent
}

data class ShareState(val shareAction: AsyncAction<List<RoomId>>)

class SharePresenter(
    private val shareIntentData: ShareIntentData,
    private val matrixClient: MatrixClient,
) {
    private var shareActionState: AsyncAction<List<RoomId>> = AsyncAction.Uninitialized

    val state: ShareState get() = ShareState(shareActionState)

    fun onRoomSelected(roomIds: List<RoomId>) {
        shareActionState = AsyncAction.Loading
        shareActionState = runCatching {
            val result = roomIds
                .map { roomId -> matrixClient.sendText(roomId, shareIntentData.text).isSuccess }
                .all { it }
            if (!result) {
                error("Failed to handle incoming share intent")
            }
            roomIds
        }.fold(onSuccess = { AsyncAction.Success(it) }, onFailure = { AsyncAction.Failure(it) })
    }

    fun handleEvent(event: ShareEvent) {
        when (event) {
            ShareEvent.ClearError -> shareActionState = AsyncAction.Uninitialized
        }
    }
}
