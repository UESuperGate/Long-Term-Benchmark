import { RoomDetailsEditParams, RoomDetailsSaveState } from '../model/RoomDetailsEditPage/RoomDetailsEditModels'

@ObservedV2
export class RoomDetailsEditPageViewModel {
  @Trace roomId: string = ''
  @Trace originalName: string = ''
  @Trace originalTopic: string = ''
  @Trace originalAvatar: string = ''
  @Trace rawName: string = ''
  @Trace topic: string = ''
  @Trace avatarUrl: string = ''
  @Trace isSpace: boolean = false
  @Trace canChangeName: boolean = false
  @Trace canChangeTopic: boolean = false
  @Trace canChangeAvatar: boolean = false
  @Trace saveState: RoomDetailsSaveState = 'idle'
  private saveChanges?: (roomId: string, name?: string, topic?: string, avatarUrl?: string) => Promise<void>

  load(params?: RoomDetailsEditParams): void {
    this.roomId = params?.roomId ?? ''
    this.originalName = (params?.rawName ?? '').trim()
    this.originalTopic = (params?.topic ?? '').trim()
    this.originalAvatar = params?.avatarUrl ?? ''
    this.rawName = this.originalName
    this.topic = this.originalTopic
    this.avatarUrl = this.originalAvatar
    this.isSpace = params?.isSpace ?? false
    this.canChangeName = params?.canChangeName ?? false
    this.canChangeTopic = params?.canChangeTopic ?? false
    this.canChangeAvatar = params?.canChangeAvatar ?? false
    this.saveChanges = params?.saveChanges
  }

  saveButtonEnabled(): boolean {
    return (this.canChangeName && this.rawName.trim() !== this.originalName) ||
      (this.canChangeTopic && this.topic.trim() !== this.originalTopic) ||
      (this.canChangeAvatar && this.avatarUrl !== this.originalAvatar)
  }

  updateName(value: string): void { if (this.canChangeName) this.rawName = value }
  updateTopic(value: string): void { if (this.canChangeTopic) this.topic = value }
  // SETTER-UNUSED: AvatarActionBottomSheet integration calls this after a picker or remove action (RoomDetailsEditPresenter.kt:126-140).
  updateAvatar(uri: string): void { if (this.canChangeAvatar) this.avatarUrl = uri }

  backShouldPop(): boolean {
    if (this.saveState === 'confirming' || this.saveState === 'loading') return false
    if (!this.saveButtonEnabled()) return true
    this.saveState = 'confirming'
    return false
  }

  save(): void {
    if (!this.saveButtonEnabled() || this.saveState === 'loading') return
    if (!this.saveChanges || !this.roomId) { this.saveState = 'failure'; return }
    this.saveState = 'loading'
    const name = this.canChangeName && this.rawName.trim() && this.rawName.trim() !== this.originalName ?
      this.rawName.trim() : undefined
    const topic = this.canChangeTopic && this.topic.trim() !== this.originalTopic ? this.topic.trim() : undefined
    const avatar = this.canChangeAvatar && this.avatarUrl !== this.originalAvatar ? this.avatarUrl : undefined
    this.saveChanges(this.roomId, name, topic, avatar).then(() => {
      this.saveState = 'success'
    }).catch((error: Error) => {
      console.error(`Room details save failed: ${error.message}`)
      this.saveState = 'failure'
    })
  }

  closeDialog(): void { this.saveState = 'idle' }
}
