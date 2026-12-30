import { LocationSettingsParams, LocationDistancePreferences } from '../model/LocationSettingsPage/LocationSettingsParams'

@ObservedV2
export class LocationSettingsPageViewModel {
  @Trace sliderValue: number = 10
  @Trace savedValue: number = 10
  private preferences?: LocationDistancePreferences
  private unsubscribe?: () => void

  load(params?: LocationSettingsParams): void {
    this.unsubscribe?.()
    this.preferences = params?.preferences
    this.savedValue = 10
    this.sliderValue = 10
    if (!this.preferences) return
    try {
      this.unsubscribe = this.preferences.subscribe((meters: number) => {
        this.savedValue = meters
        this.sliderValue = meters
      })
    } catch (_error) { /* Android keeps the default when reading fails. */ }
  }
  move(value: number): void { this.sliderValue = Math.max(1, Math.min(100, Math.round(value))) }
  async save(): Promise<void> {
    try { await this.preferences?.setLiveLocationMinimumDistanceInMetersUpdate(this.sliderValue) }
    catch (_error) { /* Keep the preview and allow another attempt. */ }
  }
  dispose(): void { this.unsubscribe?.(); this.unsubscribe = undefined }
}
