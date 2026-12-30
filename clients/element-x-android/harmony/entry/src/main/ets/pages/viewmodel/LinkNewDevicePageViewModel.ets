export type LinkSupportState = 'loading' | 'supported' | 'unsupported' | 'failure'
export type QrCodeState = 'uninitialized' | 'loading' | 'ready' | 'failure'

export interface LinkNewDeviceService {
  canLinkNewDevice(): Promise<boolean>
  start(type: 'Mobile' | 'Desktop'): Promise<void>
  reset(): Promise<void>
}

@ObservedV2
export class LinkNewDevicePageViewModel {
  @Trace support: LinkSupportState = 'loading'
  @Trace qrCode: QrCodeState = 'uninitialized'
  @Trace errorMessage: string = ''
  private service?: LinkNewDeviceService

  async initialize(service?: LinkNewDeviceService): Promise<void> {
    this.service = service
    this.support = 'loading'
    if (!service) { this.support = 'unsupported'; return }
    try { this.support = await service.canLinkNewDevice() ? 'supported' : 'unsupported' }
    catch (_error) { this.support = 'failure' }
  }

  async selectDevice(type: 'Mobile' | 'Desktop'): Promise<void> {
    if (this.support !== 'supported' || this.qrCode !== 'uninitialized') { return }
    this.qrCode = 'loading'
    try {
      if (!this.service) throw new Error('Device linking service unavailable')
      await this.service.start(type)
      this.qrCode = 'ready'
    } catch (error) {
      this.errorMessage = String(error)
      this.qrCode = 'failure'
    }
  }

  async closeError(): Promise<void> {
    try {
      await this.service?.reset()
      this.errorMessage = ''
      this.qrCode = 'uninitialized'
    } catch (error) { this.errorMessage = String(error) }
  }
}
