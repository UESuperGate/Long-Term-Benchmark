export interface LocationSettingsParams {
  liveLocationMinimumDistanceUpdate?: number
  onOpenAppSettingsClick?: () => void
  preferences?: LocationDistancePreferences
}

export interface LocationDistancePreferences {
  subscribe(onValue: (meters: number) => void): () => void
  setLiveLocationMinimumDistanceInMetersUpdate(meters: number): Promise<void>
}
