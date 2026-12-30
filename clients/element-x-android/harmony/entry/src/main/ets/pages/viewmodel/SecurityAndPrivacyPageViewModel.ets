import { SecurityAndPrivacyParams, SecurityPrivacySettings, SecurityPrivacyPermissions,
  SecurityRoomAccess, SecurityHistory, SecuritySaveState } from '../model/SecurityAndPrivacyPage/SecurityPrivacyModels'

@ObservedV2
export class SecurityAndPrivacyPageViewModel {
  private cloneSettings(value: SecurityPrivacySettings): SecurityPrivacySettings {
    return {
      roomAccess: value.roomAccess, encrypted: value.encrypted, history: value.history,
      address: value.address, visibleInDirectory: value.visibleInDirectory,
      directoryState: value.directoryState, spaceIds: value.spaceIds
    }
  }
  @Trace roomId: string = ''
  @Trace homeserverName: string = ''
  @Trace isSpace: boolean = false
  @Trace encryptionDisabledByHomeserver: boolean = false
  @Trace knockEnabled: boolean = false
  @Trace selectionMode: string = 'none'
  @Trace singleSpaceId: string = ''
  @Trace singleSpaceName: string = ''
  @Trace permissions: SecurityPrivacyPermissions = {
    canChangeRoomAccess: false, canChangeRoomVisibility: false,
    canChangeEncryption: false, canChangeHistoryVisibility: false
  }
  @Trace saved: SecurityPrivacySettings = {
    roomAccess: 'inviteOnly', encrypted: true, history: 'shared',
    visibleInDirectory: false, directoryState: 'uninitialized'
  }
  @Trace edited: SecurityPrivacySettings = {
    roomAccess: 'inviteOnly', encrypted: true, history: 'shared',
    visibleInDirectory: false, directoryState: 'uninitialized'
  }
  @Trace encryptionConfirmation: boolean = false
  @Trace saveState: SecuritySaveState = 'idle'
  private hasRoomState: boolean = false
  private saveSettings?: (roomId: string, before: SecurityPrivacySettings,
    after: SecurityPrivacySettings) => Promise<void>

  load(params?: SecurityAndPrivacyParams): void {
    this.roomId = params?.roomId ?? ''
    this.homeserverName = params?.homeserverName ?? ''
    this.isSpace = params?.isSpace ?? false
    this.encryptionDisabledByHomeserver = params?.encryptionDisabledByHomeserver ?? false
    this.knockEnabled = params?.knockEnabled ?? false
    this.permissions = params?.permissions ?? this.permissions
    this.saveSettings = params?.saveSettings
    this.hasRoomState = params?.savedSettings !== undefined
    this.selectionMode = params?.spaceSelectionMode ?? 'none'
    this.singleSpaceId = params?.singleSpaceId ?? ''
    this.singleSpaceName = params?.singleSpaceName ?? ''
    if (params?.savedSettings) {
      this.saved = params.savedSettings
      this.edited = this.cloneSettings(params.savedSettings)
    }
  }

  canSave(): boolean {
    return this.hasRoomState && this.roomId.length > 0 && (this.saved.roomAccess !== this.edited.roomAccess ||
      this.saved.encrypted !== this.edited.encrypted ||
      this.saved.history !== this.edited.history ||
      this.saved.visibleInDirectory !== this.edited.visibleInDirectory ||
      this.saved.address !== this.edited.address ||
      (this.saved.spaceIds ?? []).join(',') !== (this.edited.spaceIds ?? []).join(','))
  }

  showSpaceMember(): boolean {
    return this.saved.roomAccess === 'spaceMember' || this.selectionMode !== 'none'
  }
  showAskToJoin(): boolean {
    return this.saved.roomAccess === 'askToJoin' || (this.knockEnabled && this.selectionMode === 'none')
  }
  showAskToJoinSpaceMember(): boolean {
    return this.saved.roomAccess === 'askToJoinSpaceMember' || (this.knockEnabled && this.selectionMode !== 'none')
  }
  showManageSpaces(): boolean {
    return this.selectionMode === 'multiple' &&
      (this.edited.roomAccess === 'spaceMember' || this.edited.roomAccess === 'askToJoinSpaceMember')
  }
  showRoomVisibility(): boolean {
    return this.permissions.canChangeRoomVisibility &&
      (this.edited.roomAccess === 'anyone' || this.edited.roomAccess === 'askToJoin' ||
      this.edited.roomAccess === 'askToJoinSpaceMember')
  }
  showEncryption(): boolean {
    return !this.encryptionDisabledByHomeserver && this.permissions.canChangeEncryption && !this.isSpace
  }
  showHistory(): boolean {
    return this.permissions.canChangeHistoryVisibility && !this.isSpace
  }
  historyOptions(): SecurityHistory[] {
    return this.edited.roomAccess === 'anyone' && !this.edited.encrypted ?
      ['shared', 'worldReadable'] : ['invited', 'shared']
  }

  changeAccess(access: SecurityRoomAccess): void {
    const next = this.cloneSettings(this.edited)
    next.roomAccess = access
    next.spaceIds = access === 'spaceMember' || access === 'askToJoinSpaceMember' ?
      (this.singleSpaceId ? [this.singleSpaceId] : this.edited.spaceIds) : []
    this.edited = next
    if (!this.historyOptions().includes(this.edited.history)) {
      const next = this.cloneSettings(this.edited)
      next.history = this.edited.history === 'worldReadable' ? 'invited' : 'shared'
      this.edited = next
    }
  }

  changeHistory(history: SecurityHistory): void {
    if (this.historyOptions().includes(history)) {
      const next = this.cloneSettings(this.edited)
      next.history = history
      this.edited = next
    }
  }

  toggleDirectory(): void {
    if (this.edited.directoryState === 'success') {
      const next = this.cloneSettings(this.edited)
      next.visibleInDirectory = !this.edited.visibleInDirectory
      this.edited = next
    }
  }

  toggleEncryption(): void {
    if (!this.showEncryption() || this.saved.encrypted) return
    if (this.edited.encrypted) {
      const next = this.cloneSettings(this.edited)
      next.encrypted = false
      this.edited = next
    }
    else this.encryptionConfirmation = true
  }
  // SETTER-UNUSED: Encryption ConfirmationDialog host calls this on dismiss (SecurityAndPrivacyView.kt:404).
  cancelEncryption(): void { this.encryptionConfirmation = false }
  // SETTER-UNUSED: Encryption ConfirmationDialog host calls this on submit (SecurityAndPrivacyView.kt:405).
  confirmEncryption(): void {
    this.encryptionConfirmation = false
    const next = this.cloneSettings(this.edited)
    next.encrypted = true
    this.edited = next
    if (!this.historyOptions().includes(this.edited.history)) {
      const historyNext = this.cloneSettings(this.edited)
      historyNext.history = 'invited'
      this.edited = historyNext
    }
  }

  backShouldPop(): boolean {
    if (!this.canSave() || this.saveState === 'confirming') return true
    this.saveState = 'confirming'
    return false
  }
  // SETTER-UNUSED: SaveChangesDialog host calls this on dismiss (SecurityAndPrivacyView.kt:153).
  dismissExit(): void { this.saveState = 'idle' }

  save(): void {
    if (!this.canSave() || this.saveState === 'loading') return
    if (!this.saveSettings) { this.saveState = 'failure'; return }
    this.saveState = 'loading'
    const next = this.cloneSettings(this.edited)
    this.saveSettings(this.roomId, this.cloneSettings(this.saved), next).then(() => {
      this.saved = next
      this.saveState = 'success'
    }).catch((error: Error) => {
      console.error(`Security settings save failed: ${error.message}`)
      this.saveState = 'failure'
    })
  }
  // SETTER-UNUSED: AsyncActionView host calls this after save error dismissal (SecurityAndPrivacyView.kt:145).
  dismissSaveError(): void { this.saveState = 'idle' }
  // SETTER-UNUSED: AsyncActionView host calls this on retry (SecurityAndPrivacyView.kt:164).
  retrySave(): void {
    this.saveState = 'idle'
    this.save()
  }
}
