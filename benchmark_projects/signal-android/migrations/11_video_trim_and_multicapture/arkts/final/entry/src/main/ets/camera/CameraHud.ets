/* v8.32.0 camera HUD with MultiCaptureMode toggle and recording visibility gate. */

export enum MultiCaptureMode {
  NONE = 'NONE',
  ON = 'ON',
  OFF = 'OFF'
}

export class CameraScreenState {
  isRecording: boolean = false;
  selectedCaptureMode: string = 'PHOTO';
  multiCaptureMode: MultiCaptureMode = MultiCaptureMode.OFF;

  get multiCaptureToggleVisible(): boolean {
    return this.multiCaptureMode !== MultiCaptureMode.NONE && !this.isRecording;
  }
}

export class StandardCameraHudController {
  state: CameraScreenState = new CameraScreenState();

  setRecording(recording: boolean): void {
    this.state.isRecording = recording;
  }

  setCaptureMode(mode: string): void {
    this.state.selectedCaptureMode = mode;
  }

  setMultiCaptureEnabled(enabled: boolean): void {
    this.state.multiCaptureMode = enabled ? MultiCaptureMode.ON : MultiCaptureMode.OFF;
  }
}
