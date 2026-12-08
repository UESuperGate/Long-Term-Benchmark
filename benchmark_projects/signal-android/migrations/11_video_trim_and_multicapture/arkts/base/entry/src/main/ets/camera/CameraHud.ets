/* v8.30.3 camera HUD: no MultiCaptureMode toggle. */

export class CameraScreenState {
  isRecording: boolean = false;
  selectedCaptureMode: string = 'PHOTO';
}

export class StandardCameraHudController {
  state: CameraScreenState = new CameraScreenState();

  setRecording(recording: boolean): void {
    this.state.isRecording = recording;
  }

  setCaptureMode(mode: string): void {
    this.state.selectedCaptureMode = mode;
  }
}
