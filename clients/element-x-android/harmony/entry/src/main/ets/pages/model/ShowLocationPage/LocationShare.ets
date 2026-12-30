export interface LocationShare {
  userId: string
  displayName: string
  avatarUrl?: string
  formattedTimestamp?: string
  latitude: number
  longitude: number
  isLive: boolean
  assetType?: 'pin' | 'user'
  isOwnUser?: boolean
}

export interface ShowLocationPageParams {
  mode?: 'static' | 'live'
  senderId?: string
  shares?: LocationShare[]
  focusedLocation?: LocationShare
  hideUserLocationPuck?: boolean
  appName?: string
  showConstraints?: boolean
  service?: ShowLocationService
}

export interface LiveLocationRecord {
  userId: string
  displayName?: string
  avatarUrl?: string
  startTs: number
  timeout: number
  lastLocation?: GeoUriLocation
}

export interface GeoUriLocation {
  geoUri: string
}

export interface Coordinates {
  latitude: number
  longitude: number
}

export type ShowLocationConstraint = 'permissionRationale' | 'permissionDenied' | 'serviceDisabled'

export interface ShowLocationService {
  subscribeLive(onRecords: (records: LiveLocationRecord[]) => void): () => void
  ownUserId(): string
  checkConstraints(): Promise<ShowLocationConstraint | 'ready'>
  requestPermissions(): Promise<void>
  openAppSettings(): Promise<void>
  openLocationSettings(): Promise<void>
  currentLocation(): Promise<Coordinates | undefined>
  openExternalMap(uri: string): Promise<void>
  stopOwnLiveLocation(): Promise<void>
}
