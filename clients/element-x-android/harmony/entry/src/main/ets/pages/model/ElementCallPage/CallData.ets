export interface CallData {
  sessionId: string
  roomId: string
  isAudioCall: boolean
}

export interface CallParams {
  EXTRA_CALL_TYPE?: CallData
  callData?: CallData
  roomId?: string
  sessionId?: string
  isAudioCall?: boolean
  widgetUrl?: string
  urlError?: string
  webViewError?: string
  bluetoothDisabled?: boolean
}
