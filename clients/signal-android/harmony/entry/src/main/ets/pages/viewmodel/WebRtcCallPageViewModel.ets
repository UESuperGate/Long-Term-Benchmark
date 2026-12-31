// UI state adapted from CallScreen.kt and CallControls.kt.
// TODO(data-layer) Bind these fields to the call service and recipient repository.
@ObservedV2
export class WebRtcCallPageViewModel {
  @Trace phase: string = 'preJoin'
  @Trace recipientName: string = ''
  @Trace callStatus: string = ''
  @Trace videoCall: boolean = false
  @Trace cameraEnabled: boolean = false
  @Trace microphoneEnabled: boolean = true
  @Trace speakerEnabled: boolean = false
  @Trace ringGroup: boolean = false
  @Trace isGroupCall: boolean = false
  @Trace isCallLink: boolean = false
  @Trace controlsVisible: boolean = true
  @Trace infoExpanded: boolean = false
  @Trace overflowVisible: boolean = false
  @Trace waitingToBeLetIn: boolean = false
  @Trace pendingCount: number = 0
  @Trace participantNames: string[] = []
  @Trace popup: string = ''

  startCall(): void {
    this.phase = 'outgoing'
    this.callStatus = ''
  }

  acceptCall(withVideo: boolean): void {
    this.cameraEnabled = withVideo
    this.phase = 'connected'
  }

  endCall(): void {
    this.phase = 'ended'
  }

  toggleCamera(): void {
    this.cameraEnabled = !this.cameraEnabled
  }

  toggleMicrophone(): void {
    this.microphoneEnabled = !this.microphoneEnabled
  }

  toggleSpeaker(): void {
    this.speakerEnabled = !this.speakerEnabled
  }
}
