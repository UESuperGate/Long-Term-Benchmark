import { ConfigureParentSpace, ConfigureRoomParams, RoomJoinRule,
  RoomAddressValidity, RoomCreateState, RoomCreateDraft } from '../model/ConfigureRoomPage/ConfigureRoomModels'

@ObservedV2
export class ConfigureRoomPageViewModel {
  @Trace isSpace: boolean = false
  @Trace roomName: string = ''
  @Trace topic: string = ''
  @Trace avatarUri: string = ''
  @Trace spaces: ConfigureParentSpace[] = []
  @Trace parentSpaceId: string = ''
  @Trace homeserverName: string = ''
  @Trace knockEnabled: boolean = false
  @Trace joinRule: RoomJoinRule = 'private'
  @Trace address: string = ''
  @Trace addressEdited: boolean = false
  @Trace addressValidity: RoomAddressValidity = 'unknown'
  @Trace createState: RoomCreateState = 'idle'
  @Trace createdRoomId: string = ''
  private params?: ConfigureRoomParams
  private addressRequest: number = 0

  load(params?: ConfigureRoomParams): void {
    this.params = params
    this.isSpace = params?.isSpace ?? false
    this.spaces = params?.spaces ?? []
    this.homeserverName = params?.homeserverName ?? ''
    this.knockEnabled = params?.knockEnabled ?? false
    const parent = this.spaces.find((item: ConfigureParentSpace) => item.roomId === params?.parentSpaceId)
    if (parent) {
      this.parentSpaceId = parent.roomId
      this.joinRule = 'restricted'
    }
  }

  selectedSpace(): ConfigureParentSpace | undefined {
    return this.spaces.find((item: ConfigureParentSpace) => item.roomId === this.parentSpaceId)
  }

  availableRules(): RoomJoinRule[] {
    if (this.parentSpaceId && !this.selectedSpace()?.isPublic) {
      return this.knockEnabled ? ['restricted', 'knockRestricted', 'private'] : ['restricted', 'private']
    }
    return this.knockEnabled && !this.isSpace ? ['public', 'knock', 'private'] : ['public', 'private']
  }

  isValid(): boolean {
    return this.roomName.length > 0 && this.availableRules().includes(this.joinRule) &&
      (this.joinRule === 'private' || this.joinRule === 'restricted' || this.joinRule === 'knockRestricted' ||
      this.addressValidity === 'valid')
  }

  setRoomName(value: string): void {
    this.roomName = value
    if (!this.addressEdited && (this.joinRule === 'public' || this.joinRule === 'knock')) {
      this.address = value.toLowerCase().replace(/[^a-z0-9._=-]+/g, '-').replace(/^-|-$/g, '')
      this.validateAddress()
    }
  }

  setTopic(value: string): void { this.topic = value }

  // SETTER-UNUSED: ModalBottomSheet host will call this after a parent space choice (SelectParentSpaceOptions.kt:102).
  selectParentSpace(id: string): void {
    this.parentSpaceId = id
    const rules = this.availableRules()
    if (!rules.includes(this.joinRule)) this.selectRule('private')
  }

  selectRule(rule: RoomJoinRule): void {
    if (!this.availableRules().includes(rule)) return
    this.joinRule = rule
    if ((rule === 'public' || rule === 'knock') && !this.addressEdited) {
      this.address = this.roomName.toLowerCase().replace(/[^a-z0-9._=-]+/g, '-').replace(/^-|-$/g, '')
      this.validateAddress()
    }
  }

  setAddress(value: string): void {
    this.address = value.toLowerCase()
    this.addressEdited = true
    this.validateAddress()
  }

  private validateAddress(): void {
    const address = this.address
    if (!/^[a-z0-9._=-]+$/.test(address)) { this.addressValidity = 'invalid'; return }
    if (!this.params?.validateAddress) { this.addressValidity = 'unknown'; return }
    const request = ++this.addressRequest
    this.addressValidity = 'unknown'
    this.params.validateAddress(address).then((available: boolean) => {
      if (request === this.addressRequest) this.addressValidity = available ? 'valid' : 'notAvailable'
    }).catch((error: Error) => {
      console.error(`Room address check failed: ${error.message}`)
      if (request === this.addressRequest) this.addressValidity = 'unknown'
    })
  }

  create(): void {
    if (!this.isValid() || this.createState === 'loading') return
    if (!this.params?.createRoom) { this.createState = 'failure'; return }
    this.createState = 'loading'
    const draft: RoomCreateDraft = { isSpace: this.isSpace, name: this.roomName, topic: this.topic,
      avatarUri: this.avatarUri, parentSpaceId: this.parentSpaceId, joinRule: this.joinRule, address: this.address }
    this.params.createRoom(draft).then((roomId: string) => {
      this.createdRoomId = roomId
      this.createState = 'success'
    }).catch((error: Error) => {
      console.error(`Room creation failed: ${error.message}`)
      this.createState = 'failure'
    })
  }

  // SETTER-UNUSED: RetryDialog host will call this on error dismissal (ConfigureRoomView.kt:169).
  cancelCreate(): void { this.createState = 'idle' }
  // SETTER-UNUSED: RetryDialog host will call this on retry (ConfigureRoomView.kt:168).
  retryCreate(): void {
    this.createState = 'idle'
    this.create()
  }
}
