package org.signal.camera

enum class CaptureButtonMode {
    PHOTO,
    VIDEO
}

enum class MultiCaptureMode {
    NONE,
    ON,
    OFF
}

data class CameraScreenState(
    val isRecording: Boolean = false,
    val selectedCaptureMode: CaptureButtonMode = CaptureButtonMode.PHOTO,
    val multiCaptureMode: MultiCaptureMode = MultiCaptureMode.OFF
) {
    val multiCaptureToggleVisible: Boolean
        get() = multiCaptureMode != MultiCaptureMode.NONE && !isRecording
}

sealed interface StandardCameraHudEvents {
    data object ToggleFlash : StandardCameraHudEvents
    data object ToggleMultiCapture : StandardCameraHudEvents
    data object CloseClick : StandardCameraHudEvents
}

/** v8.32.0 camera HUD with MultiCaptureMode toggle and recording visibility gate. */
class StandardCameraHudController {
    var state: CameraScreenState = CameraScreenState()
        private set

    fun setRecording(recording: Boolean) {
        state = state.copy(isRecording = recording)
    }

    fun setCaptureMode(mode: CaptureButtonMode) {
        state = state.copy(selectedCaptureMode = mode)
    }

    fun setMultiCaptureEnabled(enabled: Boolean) {
        state = state.copy(multiCaptureMode = if (enabled) MultiCaptureMode.ON else MultiCaptureMode.OFF)
    }
}
