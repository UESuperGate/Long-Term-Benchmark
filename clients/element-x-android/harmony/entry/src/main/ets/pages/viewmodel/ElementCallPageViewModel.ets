import { CallData, CallParams } from '../model/ElementCallPage/CallData'

export interface ElementCallService {
  widgetUrl(call: CallData): Promise<string>
  hangUp(call: CallData): Promise<void>
  contentLoaded(call: CallData): Promise<void>
}

@ObservedV2
export class ElementCallPageViewModel {
  service?: ElementCallService
  @Trace widgetUrl: string = ''
  @Trace urlError?: string
  @Trace webViewError?: string
  @Trace bluetoothDisabled: boolean = false
  @Trace hangupError: string = ''
  private call?: CallData
  private timeout: number = -1
  private loaded: boolean = false

  async start(params?: CallParams): Promise<boolean> {
    if (!params) {
      return false
    }
    this.call = params.EXTRA_CALL_TYPE ?? params.callData
    if (!this.call && params.roomId) {
      this.call = { roomId: params.roomId, sessionId: params.sessionId ?? '', isAudioCall: params.isAudioCall ?? false }
    }
    if (!this.call && !params.widgetUrl && params.urlError === undefined && params.webViewError === undefined) {
      return false
    }
    this.urlError = params.urlError
    this.webViewError = params.webViewError
    this.bluetoothDisabled = params.bluetoothDisabled ?? false
    if (params.widgetUrl?.startsWith('https://')) {
      this.widgetUrl = params.widgetUrl
    }
    if (!this.widgetUrl && this.call && this.service && !this.urlError) {
      try {
        const url = await this.service.widgetUrl(this.call)
        if (!url.startsWith('https://')) throw new Error('Invalid call widget URL')
        this.widgetUrl = url
      } catch (e) { this.urlError = String(e) }
    }
    if (this.urlError === undefined && this.webViewError === undefined) {
      this.timeout = setTimeout(() => this.fail(''), 10000)
    }
    return true
  }

  async pageLoaded(): Promise<void> {
    this.loaded = true
    this.stop()
    if (this.call && this.service) {
      try { await this.service.contentLoaded(this.call) }
      catch (e) { this.webViewError = String(e) }
    }
  }

  async hangUp(): Promise<boolean> {
    try {
      if (this.call && this.service) await this.service.hangUp(this.call)
      else if (this.call) throw new Error('Call service unavailable')
      this.stop()
      return true
    } catch (e) { this.hangupError = String(e); return false }
  }

  fail(description: string): void {
    if (!this.loaded) {
      this.stop()
      this.webViewError = description
    }
  }

  dismissAudioError(): void {
    this.bluetoothDisabled = false
  }

  stop(): void {
    clearTimeout(this.timeout)
    this.timeout = -1
  }
}
