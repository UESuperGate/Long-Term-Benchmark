import { NotificationSettingsData, PushDistributorOption } from '../model/NotificationSettingsPage/NotificationSettingsData'

export interface NotificationSettingsService {
  read(): Promise<NotificationSettingsData>
  systemPermissions(): Promise<NotificationSystemPermissions>
  fixConfiguration(): Promise<void>
  setNotifications(enabled: boolean): Promise<void>
  setAtRoom(enabled: boolean): Promise<void>
  setInvites(enabled: boolean): Promise<void>
  setMode(kind: string, mode: string): Promise<void>
  setSound(kind: string, sound: string): Promise<void>
  pickSound(kind: string): Promise<string | undefined>
  registerDistributor(option: PushDistributorOption): Promise<void>
}

export interface NotificationSystemPermissions {
  notifications: boolean
  fullScreenIntent: boolean
}

@ObservedV2
export class NotificationSettingsPageViewModel {
  service?: NotificationSettingsService
  @Trace serviceError: string = ''
  @Trace matrixStatus: string = 'uninitialized'
  @Trace fixFailed: boolean = false
  @Trace appNotificationsEnabled: boolean = false
  @Trace systemNotificationsEnabled: boolean = true
  @Trace fullScreenIntentGranted: boolean = true
  @Trace groupMode: string = ''
  @Trace directMode: string = ''
  @Trace atRoomNotificationsEnabled: boolean = false
  @Trace inviteForMeNotificationsEnabled: boolean = false
  @Trace messageSound: string = 'SystemDefault'
  @Trace callRingtone: string = 'SystemDefault'
  @Trace messageSoundCopyError: boolean = false
  @Trace callRingtoneCopyError: boolean = false
  @Trace currentPushDistributor: string = ''
  @Trace currentPushStatus: string = 'uninitialized'
  @Trace availablePushDistributors: PushDistributorOption[] = []
  @Trace changeAction: string = 'idle'
  @Trace dialog: string = ''
  // STATE-UNREAD: Android's one-shot picker launch counters are host events, pending system picker integration.
  @Trace pendingMessageSoundPickerLaunch: number = 0
  // STATE-UNREAD: Android's one-shot picker launch counters are host events, pending system picker integration.
  @Trace pendingCallRingtonePickerLaunch: number = 0

  load(data: NotificationSettingsData): void {
    this.matrixStatus = data.matrixStatus ?? 'uninitialized'
    this.fixFailed = data.fixFailed ?? false
    this.appNotificationsEnabled = data.appNotificationsEnabled ?? false
    this.systemNotificationsEnabled = data.systemNotificationsEnabled ?? true
    this.fullScreenIntentGranted = data.fullScreenIntentGranted ?? true
    this.groupMode = data.groupMode ?? ''
    this.directMode = data.directMode ?? ''
    this.atRoomNotificationsEnabled = data.atRoomNotificationsEnabled ?? false
    this.inviteForMeNotificationsEnabled = data.inviteForMeNotificationsEnabled ?? false
    this.messageSound = data.messageSound ?? 'SystemDefault'
    this.callRingtone = data.callRingtone ?? 'SystemDefault'
    this.messageSoundCopyError = data.messageSoundCopyError ?? false
    this.callRingtoneCopyError = data.callRingtoneCopyError ?? false
    this.currentPushDistributor = data.currentPushDistributor ?? ''
    this.currentPushStatus = data.currentPushStatus ?? 'uninitialized'
    this.availablePushDistributors = data.availablePushDistributors ?? []
    this.changeAction = data.changeAction ?? 'idle'
  }
  showAdvancedSettings(): boolean {
    return this.currentPushStatus === 'failure' || this.availablePushDistributors.length > 1
  }
  async refresh(): Promise<void> {
    if (!this.service) return
    try { this.load(await this.service.read()) }
    catch (e) { this.serviceError = String(e) }
  }
  async refreshSystemNotifications(): Promise<void> {
    if (!this.service) return
    try {
      const value = await this.service.systemPermissions()
      this.systemNotificationsEnabled = value.notifications
      this.fullScreenIntentGranted = value.fullScreenIntent
    } catch (e) { this.serviceError = String(e) }
  }
  async fixConfiguration(): Promise<void> {
    this.changeAction = 'loading'
    try {
      if (!this.service) throw new Error('Notification settings service unavailable')
      await this.service.fixConfiguration()
      await this.refresh()
      this.changeAction = 'idle'
    } catch (e) { this.fixFailed = true; this.changeAction = 'error'; this.serviceError = String(e) }
  }
  async toggleNotifications(enabled: boolean): Promise<void> {
    try {
      if (!this.service) throw new Error('Notification settings service unavailable')
      await this.service.setNotifications(enabled)
      this.appNotificationsEnabled = enabled
      await this.refreshSystemNotifications()
    } catch (e) { this.serviceError = String(e); this.changeAction = 'error' }
  }
  async toggleAtRoom(enabled: boolean): Promise<void> {
    try {
      if (!this.service) throw new Error('Notification settings service unavailable')
      await this.service.setAtRoom(enabled)
      this.atRoomNotificationsEnabled = enabled
    } catch (e) { this.serviceError = String(e); this.changeAction = 'error' }
  }
  async toggleInvites(enabled: boolean): Promise<void> {
    try {
      if (!this.service) throw new Error('Notification settings service unavailable')
      await this.service.setInvites(enabled)
      this.inviteForMeNotificationsEnabled = enabled
    } catch (e) { this.serviceError = String(e); this.changeAction = 'error' }
  }
  async chooseMode(kind: string, mode: string): Promise<void> {
    this.dialog = ''
    try {
      if (!this.service) throw new Error('Notification settings service unavailable')
      await this.service.setMode(kind, mode)
      if (kind === 'groupMode') this.groupMode = mode
      else this.directMode = mode
    } catch (e) { this.serviceError = String(e); this.changeAction = 'error' }
  }
  openDialog(dialog: string): void { this.dialog = dialog }
  dismissDialog(): void { this.dialog = '' }
  async selectMessageSound(sound: string): Promise<void> {
    this.dialog = ''
    try {
      if (!this.service) throw new Error('Sound picker unavailable')
      if (sound === 'Other') { this.pendingMessageSoundPickerLaunch++; sound = await this.service.pickSound('message') ?? ''; if (!sound) return }
      await this.service.setSound('message', sound)
      this.messageSound = sound
    } catch (e) { this.messageSoundCopyError = true; this.serviceError = String(e) }
  }
  async selectCallRingtone(sound: string): Promise<void> {
    this.dialog = ''
    try {
      if (!this.service) throw new Error('Sound picker unavailable')
      if (sound === 'Other') { this.pendingCallRingtonePickerLaunch++; sound = await this.service.pickSound('call') ?? ''; if (!sound) return }
      await this.service.setSound('call', sound)
      this.callRingtone = sound
    } catch (e) { this.callRingtoneCopyError = true; this.serviceError = String(e) }
  }
  async selectDistributor(index: number): Promise<void> {
    this.dialog = ''
    const selected = this.availablePushDistributors[index]
    if (!selected || selected.name === this.currentPushDistributor) return
    this.currentPushStatus = 'loading'
    try {
      if (!this.service) throw new Error('Push registration unavailable')
      await this.service.registerDistributor(selected)
      this.currentPushDistributor = selected.name
      this.currentPushStatus = 'success'
    } catch (e) { this.currentPushStatus = 'failure'; this.serviceError = String(e) }
  }
  dismissMessageSoundError(): void { this.messageSoundCopyError = false }
  dismissCallRingtoneError(): void { this.callRingtoneCopyError = false }
  clearChangeError(): void { this.changeAction = 'idle'; this.fixFailed = false; this.serviceError = '' }
}
