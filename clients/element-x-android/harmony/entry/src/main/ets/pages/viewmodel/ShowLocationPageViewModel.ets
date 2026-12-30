import { LocationShare, ShowLocationPageParams, ShowLocationService, LiveLocationRecord,
  ShowLocationConstraint } from '../model/ShowLocationPage/LocationShare'

@ObservedV2
export class ShowLocationPageViewModel {
  @Trace isLive: boolean = false
  @Trace shares: LocationShare[] = []
  @Trace focused?: LocationShare
  @Trace trackMyLocation: boolean = false
  @Trace hideUserLocationPuck: boolean = false
  @Trace showConstraints: boolean = false
  @Trace constraint: ShowLocationConstraint = 'permissionRationale'
  @Trace appName: string = ''
  private service?: ShowLocationService
  private unsubscribe?: () => void
  private expiryTimer: number = -1
  private records: LiveLocationRecord[] = []
  private targetUserId: string = ''
  private initiallyFocused: boolean = false

  load(params?: ShowLocationPageParams): void {
    this.dispose()
    this.service = params?.service
    this.isLive = params?.mode === 'live'
    this.hideUserLocationPuck = params?.hideUserLocationPuck ?? false
    this.appName = params?.appName ?? ''
    this.targetUserId = params?.senderId ?? ''
    this.initiallyFocused = false
    if (this.isLive) {
      this.shares = []
      this.focused = undefined
      if (this.service) {
        try { this.unsubscribe = this.service.subscribeLive((records: LiveLocationRecord[]) => {
          this.records = records
          this.publishLive()
        }) } catch (_error) { /* Keep the empty list if the room observer fails. */ }
      }
    } else {
      this.shares = params?.focusedLocation ? [params.focusedLocation] : []
      this.focused = params?.focusedLocation
    }
    void this.centerOnMe()
  }

  private parse(record: LiveLocationRecord): LocationShare | undefined {
    const uri = record.lastLocation?.geoUri ?? ''
    const match = /^geo:(-?\d+(?:\.\d+)?),(-?\d+(?:\.\d+)?)(?:;u=\d+(?:\.\d+)?)?$/.exec(uri)
    if (!match) return undefined
    const latitude = Number(match[1])
    const longitude = Number(match[2])
    if (!Number.isFinite(latitude) || !Number.isFinite(longitude)) return undefined
    return { userId: record.userId, displayName: record.displayName || record.userId,
      avatarUrl: record.avatarUrl, latitude: latitude, longitude: longitude, isLive: true,
      isOwnUser: record.userId === this.service?.ownUserId() }
  }

  private publishLive(): void {
    clearTimeout(this.expiryTimer)
    const now = Date.now()
    const active = this.records.filter((record: LiveLocationRecord) =>
      record.startTs + record.timeout > now && !!record.lastLocation)
    active.sort((a: LiveLocationRecord, b: LiveLocationRecord) => {
      const mine = this.service?.ownUserId()
      if (a.userId === mine && b.userId !== mine) return -1
      if (b.userId === mine && a.userId !== mine) return 1
      return b.startTs - a.startTs
    })
    this.shares = active.map((record: LiveLocationRecord) => this.parse(record))
      .filter((share: LocationShare | undefined) => share !== undefined) as LocationShare[]
    if (!this.initiallyFocused) {
      const target = this.shares.find((share: LocationShare) => share.userId === this.targetUserId)
      if (target) { this.focused = target; this.initiallyFocused = true }
    }
    const nextExpiry = active.reduce((value: number, record: LiveLocationRecord) =>
      Math.min(value, record.startTs + record.timeout), Number.MAX_SAFE_INTEGER)
    if (nextExpiry < Number.MAX_SAFE_INTEGER) {
      this.expiryTimer = setTimeout(() => this.publishLive(), Math.max(1, nextExpiry - now))
    }
  }

  isSheetDraggable(): boolean { return this.isLive && this.shares.length > 0 }
  focus(share: LocationShare): void { this.focused = share; this.trackMyLocation = false }

  async centerOnMe(): Promise<void> {
    if (!this.service) return
    try {
      const state = await this.service.checkConstraints()
      if (state !== 'ready') {
        this.trackMyLocation = false
        this.constraint = state
        this.showConstraints = true
        return
      }
      const point = await this.service.currentLocation()
      this.trackMyLocation = true
      this.showConstraints = false
      if (point) this.focused = { userId: this.service.ownUserId(), displayName: '',
        latitude: point.latitude, longitude: point.longitude, isLive: false }
    } catch (_error) { this.trackMyLocation = false }
  }

  async resolveConstraint(action: 'request' | 'appSettings' | 'locationSettings'): Promise<void> {
    const service = this.service
    if (!service) return
    try {
      if (action === 'request') await service.requestPermissions()
      else if (action === 'appSettings') { this.showConstraints = false; await service.openAppSettings() }
      else { this.showConstraints = false; await service.openLocationSettings() }
      await this.centerOnMe()
    } catch (_error) { /* Continue showing the room map. */ }
  }

  share(share: LocationShare): void {
    const latitude = share.latitude.toFixed(6)
    const longitude = share.longitude.toFixed(6)
    void this.service?.openExternalMap(`geo:0,0?q=${latitude},${longitude} ()`)
      .catch(() => { /* Android logs launch failures without a page dialog. */ })
  }
  stop(share: LocationShare): void {
    if (!share.isLive || !share.isOwnUser) return
    void this.service?.stopOwnLiveLocation().catch(() => { /* Observer owns visible state. */ })
  }
  dispose(): void {
    this.unsubscribe?.()
    this.unsubscribe = undefined
    clearTimeout(this.expiryTimer)
  }
}
