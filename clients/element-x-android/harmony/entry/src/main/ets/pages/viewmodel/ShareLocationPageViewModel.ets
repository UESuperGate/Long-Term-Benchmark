import { LocationDialog, LocationConstraint, MapPoint } from '../model/ShareLocationPage/ShareLocationModels'

export interface StaticLocationMessage {
  geoUri: string
  body: string
  description?: string
  zoomLevel: number
  assetType: 'SENDER' | 'PIN'
}

export interface ShareLocationService {
  checkConstraints(): Promise<LocationConstraint | 'ready'>
  requestPermissions(): Promise<void>
  openAppSettings(): Promise<void>
  openLocationSettings(): Promise<void>
  currentLocation(): Promise<MapPoint | undefined>
  canSendLiveLocation(): Promise<boolean>
  hasAcceptedDisclaimer(): Promise<boolean>
  acceptDisclaimer(): Promise<void>
  sendStatic(message: StaticLocationMessage, threadRootId?: string): Promise<void>
  startLive(durationMillis: number): Promise<void>
}

export interface ShareLocationParams {
  timelineMode: 'Live' | 'Thread'
  threadRootId?: string
  service?: ShareLocationService
}

@ObservedV2
export class ShareLocationPageViewModel {
  @Trace dialog: LocationDialog = 'none'
  @Trace constraint: LocationConstraint = 'permissionRationale'
  @Trace trackUserLocation: boolean = false
  @Trace canShareLiveLocation: boolean = true
  @Trace hasAcceptedDisclaimer: boolean = false
  @Trace selectedDuration: number = 0
  @Trace startLiveLocationPending: boolean = false
  @Trace startLiveLocationFailed: boolean = false
  @Trace staticSharePending: boolean = false
  @Trace staticShareFailed: boolean = false
  @Trace liveStarted: boolean = false
  @Trace userLocation?: MapPoint
  @Trace mapTarget: MapPoint = { latitude: 0, longitude: 0 }
  private service?: ShareLocationService
  private threadRootId?: string
  private pendingLive: boolean = false

  initialize(params?: ShareLocationParams): void {
    this.service = params?.service
    this.threadRootId = params?.threadRootId
    this.canShareLiveLocation = params?.timelineMode !== 'Thread'
    this.trackUserLocation = false
    void this.startTracking()
  }

  async startTracking(): Promise<void> {
    if (!this.service) { this.trackUserLocation = false; return }
    try {
      const state = await this.service.checkConstraints()
      if (state !== 'ready') {
        this.trackUserLocation = false
        this.constraint = state
        this.dialog = 'constraints'
        return
      }
      this.trackUserLocation = true
      const point = await this.service.currentLocation()
      if (point) { this.userLocation = point; this.mapTarget = point }
      if (this.pendingLive) await this.initiateLiveLocation()
    } catch (_error) {
      this.trackUserLocation = false
      this.constraint = 'permissionRationale'
      this.dialog = 'constraints'
    }
  }

  stopTracking(): void { this.trackUserLocation = false }
  moveCamera(point: MapPoint, userGesture: boolean): void {
    this.mapTarget = point
    if (userGesture) this.trackUserLocation = false
  }
  dismissDialog(): void { this.dialog = 'none'; this.pendingLive = false }

  async resolveConstraint(action: 'request' | 'appSettings' | 'locationSettings'): Promise<void> {
    const service = this.service
    this.dialog = 'none'
    if (!service) return
    try {
      if (action === 'request') await service.requestPermissions()
      else if (action === 'appSettings') await service.openAppSettings()
      else await service.openLocationSettings()
      await this.startTracking()
    } catch (_error) { /* Settings may have no handler; user can retry. */ }
  }

  async initiateLiveLocation(): Promise<void> {
    if (!this.canShareLiveLocation) return
    this.pendingLive = true
    if (!this.service) { this.constraint = 'notEnoughPower'; this.dialog = 'constraints'; return }
    try {
      if (!await this.service.canSendLiveLocation()) {
        this.constraint = 'notEnoughPower'; this.dialog = 'constraints'; return
      }
      const state = await this.service.checkConstraints()
      if (state !== 'ready') { this.constraint = state; this.dialog = 'constraints'; return }
      this.hasAcceptedDisclaimer = await this.service.hasAcceptedDisclaimer()
      this.selectedDuration = 0
      this.dialog = this.hasAcceptedDisclaimer ? 'durations' : 'disclaimer'
    } catch (_error) { this.constraint = 'notEnoughPower'; this.dialog = 'constraints' }
  }

  async acceptDisclaimer(): Promise<void> {
    if (!this.service) return
    try {
      await this.service.acceptDisclaimer()
      this.hasAcceptedDisclaimer = true
      await this.initiateLiveLocation()
    } catch (_error) { this.dialog = 'disclaimer' }
  }
  selectDuration(index: number): void { this.selectedDuration = Math.max(0, Math.min(2, index)) }

  async startLiveLocation(): Promise<void> {
    if (!this.service || this.startLiveLocationPending || this.dialog !== 'durations') return
    const durations: number[] = [900000, 3600000, 28800000]
    this.dialog = 'none'
    this.pendingLive = false
    this.startLiveLocationFailed = false
    this.startLiveLocationPending = true
    try {
      await this.service.startLive(durations[this.selectedDuration])
      this.liveStarted = true
    } catch (_error) { this.startLiveLocationFailed = true }
    finally { this.startLiveLocationPending = false }
  }

  async shareStaticLocation(isPinned: boolean): Promise<boolean> {
    if (!this.service || this.staticSharePending) { this.staticShareFailed = true; return false }
    const point = isPinned ? this.mapTarget : this.userLocation ?? this.mapTarget
    const geoUri = `geo:${point.latitude},${point.longitude}`
    this.staticSharePending = true
    this.staticShareFailed = false
    try {
      await this.service.sendStatic({ geoUri: geoUri, body: `Location was shared at ${geoUri}`,
        zoomLevel: 15, assetType: isPinned ? 'PIN' : 'SENDER' }, this.threadRootId)
      return true
    } catch (_) {
      this.staticShareFailed = true
      return false
    } finally {
      this.staticSharePending = false
    }
  }
}
