export interface PushDistributorOption {
  name: string
  fullName: string
}

export interface NotificationSettingsData {
  matrixStatus?: string
  fixFailed?: boolean
  appNotificationsEnabled?: boolean
  systemNotificationsEnabled?: boolean
  fullScreenIntentGranted?: boolean
  groupMode?: string
  directMode?: string
  atRoomNotificationsEnabled?: boolean
  inviteForMeNotificationsEnabled?: boolean
  messageSound?: string
  callRingtone?: string
  messageSoundCopyError?: boolean
  callRingtoneCopyError?: boolean
  currentPushDistributor?: string
  currentPushStatus?: string
  availablePushDistributors?: PushDistributorOption[]
  changeAction?: string
}
