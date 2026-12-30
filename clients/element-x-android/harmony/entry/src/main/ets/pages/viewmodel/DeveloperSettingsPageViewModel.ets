import { AppDeveloperSettingsState } from '../../components/AppDeveloperSettingsView/AppDeveloperSettingsViewModels'
import { DatabaseSizeRow, DeveloperSettingsData } from '../model/DeveloperSettingsPage/DeveloperSettingsData'

export interface DeveloperSettingsService {
  cacheSize(): Promise<string>
  databaseSizes(): Promise<DatabaseSizeRow[]>
  clearCache(): Promise<void>
  vacuumStores(): Promise<void>
  markAllRoomsAsRead(): Promise<void>
  rawPushRules(): Promise<string>
  setBrandColor(color?: string): Promise<void>
}

@ObservedV2
export class DeveloperSettingsPageViewModel {
  service?: DeveloperSettingsService
  @Trace appSettings?: AppDeveloperSettingsState
  @Trace deviceId: string = ''
  @Trace isEnterpriseBuild: boolean = false
  @Trace showColorPicker: boolean = false
  @Trace brandColor: string = ''
  @Trace cacheSize: string = ''
  @Trace cacheLoading: boolean = false
  @Trace databaseSizes: DatabaseSizeRow[] = []
  @Trace databaseSizesLoading: boolean = false
  @Trace clearCacheAction: string = 'idle'
  @Trace markAllRoomsAsReadAction: string = 'idle'
  @Trace pushRulesAction: string = 'idle'
  @Trace pushRulesError: string = ''
  @Trace error: string = ''
  @Trace pushRules: string = ''
  @Trace vacuumLoading: boolean = false
  @Trace brandColorLoading: boolean = false

  load(data: DeveloperSettingsData): void {
    this.appSettings = data.appSettings
    this.deviceId = data.deviceId ?? ''
    this.isEnterpriseBuild = data.isEnterpriseBuild ?? false
    this.brandColor = data.brandColor ?? ''
    this.cacheSize = data.cacheSize ?? ''
    this.cacheLoading = data.cacheLoading ?? false
    this.databaseSizes = data.databaseSizes ?? []
    this.databaseSizesLoading = data.databaseSizesLoading ?? false
  }
  async refresh(): Promise<void> {
    if (!this.service) return
    this.cacheLoading = true
    this.databaseSizesLoading = true
    try { this.cacheSize = await this.service.cacheSize() }
    catch (e) { this.error = String(e) }
    finally { this.cacheLoading = false }
    try { this.databaseSizes = await this.service.databaseSizes() }
    catch (e) { this.error = String(e) }
    finally { this.databaseSizesLoading = false }
  }
  showLoader(): boolean {
    return this.clearCacheAction === 'loading' || this.markAllRoomsAsReadAction === 'loading' ||
      this.pushRulesAction === 'loading' || this.vacuumLoading || this.brandColorLoading
  }
  async openPushRules(): Promise<void> {
    this.pushRulesAction = 'loading'
    try {
      if (!this.service) throw new Error('Push rules service unavailable')
      this.pushRules = await this.service.rawPushRules()
      this.pushRulesAction = 'success'
    } catch (e) { this.pushRulesError = String(e); this.pushRulesAction = 'error' }
  }
  dismissPushRulesError(): void { this.pushRulesAction = 'idle'; this.pushRulesError = '' }
  dismissPushRules(): void { this.pushRulesAction = 'idle'; this.pushRules = '' }
  requestMarkAllRead(): void { if (!this.showLoader()) this.markAllRoomsAsReadAction = 'confirming' }
  dismissMarkAllRead(): void { this.markAllRoomsAsReadAction = 'idle' }
  async confirmMarkAllRead(): Promise<void> {
    this.markAllRoomsAsReadAction = 'loading'
    try {
      if (!this.service) throw new Error('Mark all read service unavailable')
      await this.service.markAllRoomsAsRead()
      this.markAllRoomsAsReadAction = 'success'
    } catch (e) { this.error = String(e); this.markAllRoomsAsReadAction = 'idle' }
  }
  async vacuumStores(): Promise<void> {
    if (this.showLoader()) return
    this.vacuumLoading = true
    try {
      if (!this.service) throw new Error('Database maintenance service unavailable')
      await this.service.vacuumStores()
      await this.refresh()
    } catch (e) { this.error = String(e) }
    finally { this.vacuumLoading = false }
  }
  async clearCache(): Promise<void> {
    if (this.showLoader()) return
    this.clearCacheAction = 'loading'
    try {
      if (!this.service) throw new Error('Cache service unavailable')
      await this.service.clearCache()
      this.cacheSize = await this.service.cacheSize()
      this.clearCacheAction = 'success'
    } catch (e) { this.error = String(e); this.clearCacheAction = 'idle' }
  }
  openColorPicker(): void { if (!this.showLoader()) this.showColorPicker = true }
  dismissColorPicker(): void { this.showColorPicker = false }
  async chooseBrandColor(color: string): Promise<void> {
    if (!/^#[0-9a-fA-F]{6}$/.test(color)) { this.error = 'Enter a color in #RRGGBB format'; return }
    this.brandColorLoading = true
    try {
      if (!this.service) throw new Error('Brand color service unavailable')
      await this.service.setBrandColor(color.toUpperCase())
      this.brandColor = color.toUpperCase()
      this.showColorPicker = false
    } catch (e) { this.error = String(e) }
    finally { this.brandColorLoading = false }
  }
  async resetBrandColor(): Promise<void> {
    this.brandColorLoading = true
    try {
      if (!this.service) throw new Error('Brand color service unavailable')
      await this.service.setBrandColor()
      this.brandColor = ''
    } catch (e) { this.error = String(e) }
    finally { this.brandColorLoading = false }
  }
  dismissError(): void { this.error = '' }
}
