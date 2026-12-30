export type SecurityRoomAccess = 'inviteOnly' | 'anyone' | 'askToJoin' | 'spaceMember' | 'askToJoinSpaceMember'
export type SecurityHistory = 'invited' | 'shared' | 'worldReadable'
export type DirectoryState = 'uninitialized' | 'loading' | 'failure' | 'success'
export type SecuritySaveState = 'idle' | 'confirming' | 'loading' | 'failure' | 'success'

export interface SecurityPrivacySettings {
  roomAccess: SecurityRoomAccess
  encrypted: boolean
  history: SecurityHistory
  address?: string
  visibleInDirectory: boolean
  directoryState: DirectoryState
  spaceIds?: string[]
}

export interface SecurityPrivacyPermissions {
  canChangeRoomAccess: boolean
  canChangeRoomVisibility: boolean
  canChangeEncryption: boolean
  canChangeHistoryVisibility: boolean
}

export interface SecurityAndPrivacyParams {
  roomId?: string
  savedSettings?: SecurityPrivacySettings
  homeserverName?: string
  isSpace?: boolean
  encryptionDisabledByHomeserver?: boolean
  knockEnabled?: boolean
  permissions?: SecurityPrivacyPermissions
  spaceSelectionMode?: 'none' | 'single' | 'multiple'
  singleSpaceId?: string
  singleSpaceName?: string
  saveSettings?: (roomId: string, before: SecurityPrivacySettings,
    after: SecurityPrivacySettings) => Promise<void>
}
