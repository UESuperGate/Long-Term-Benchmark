package org.signal.camera

enum class CaptureButtonMode {
    PHOTO,
    VIDEO
}

data class CameraScreenState(
    val isRecording: Boolean = false,
    val selectedCaptureMode: CaptureButtonMode = CaptureButtonMode.PHOTO
)

sealed interface StandardCameraHudEvents {
    data object ToggleFlash : StandardCameraHudEvents
    data object CloseClick : StandardCameraHudEvents
}

/** v8.30.3 camera HUD: no MultiCaptureMode toggle. */
class StandardCameraHudController {
    var state: CameraScreenState = CameraScreenState()
        private set

    fun setRecording(recording: Boolean) {
        state = state.copy(isRecording = recording)
    }

    fun setCaptureMode(mode: CaptureButtonMode) {
        state = state.copy(selectedCaptureMode = mode)
    }
}
