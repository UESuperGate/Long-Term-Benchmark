import { CallNotificationData, IncomingCallParams } from '../model/IncomingCallPage/CallNotificationData'
import { CallParams } from '../model/ElementCallPage/CallData'
import { AvatarData } from '../../components/Avatar/AvatarModels'

export interface IncomingCallService {
  accept(data: CallNotificationData): Promise<void>
  decline(data: CallNotificationData): Promise<void>
  observeRinging(data: CallNotificationData, onEnded: () => void): () => void
}

@ObservedV2
export class IncomingCallPageViewModel {
  service?: IncomingCallService
  @Trace notification?: CallNotificationData
  @Trace error: string = ''
  @Trace busy: boolean = false
  private timeout: number = -1
  private unsubscribe?: () => void

  start(params: IncomingCallParams | undefined, stack: NavPathStack): void {
    const data = params?.EXTRA_NOTIFICATION_DATA
    const remaining = data?.expirationTimestamp === undefined ? undefined : data.expirationTimestamp - Date.now()
    if (!data || (remaining !== undefined && remaining <= 0)) {
      stack.pop()
      return
    }
    this.notification = data
    if (this.service) this.unsubscribe = this.service.observeRinging(data, () => {
      this.stop()
      stack.pop()
    })
    if (remaining !== undefined) {
      this.timeout = setTimeout(() => { this.stop(); stack.pop() }, remaining)
    }
  }

  avatar(): AvatarData {
    return { id: this.notification?.senderId ?? '', name: this.notification?.senderName,
      url: this.notification?.avatarUrl, size: 140 }
  }

  async finish(stack: NavPathStack, answer: boolean): Promise<void> {
    const data = this.notification
    if (!data || this.busy) return
    this.busy = true
    try {
      if (!this.service) throw new Error('Active call service unavailable')
      if (answer) await this.service.accept(data)
      else await this.service.decline(data)
      this.stop()
      if (answer) {
        const params: CallParams = {
          EXTRA_CALL_TYPE: { sessionId: data.sessionId, roomId: data.roomId, isAudioCall: data.audioOnly }
        }
        stack.replacePathByName('ElementCallPage', params)
      } else stack.pop()
    } catch (e) { this.error = String(e) }
    finally { this.busy = false }
  }

  stop(): void {
    clearTimeout(this.timeout)
    this.timeout = -1
    if (this.unsubscribe) this.unsubscribe()
    this.unsubscribe = undefined
    this.notification = undefined
  }
}
