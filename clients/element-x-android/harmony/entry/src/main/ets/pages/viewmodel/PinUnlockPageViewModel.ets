import { PinEntry } from '../../components/PinEntryTextField/PinEntryTextFieldModels'

export interface PinUnlockState { size: number; remaining: number; biometric: boolean }
export interface PinVerifyResult { success: boolean; remaining: number }
export interface PinUnlockService {
  load(): Promise<PinUnlockState>
  verify(pin: string): Promise<PinVerifyResult>
  authenticate(): Promise<'success' | 'cancelled' | 'disabled'>
  signOutAll(): Promise<void>
}

@ObservedV2
export class PinUnlockPageViewModel {
  @Trace size: number = 4
  @Trace remaining: number = 3
  @Trace biometric: boolean = false
  @Trace biometricError: string = ''
  @Trace inApp: boolean = false
  @Trace canNavigateBack: boolean = false
  @Trace value: string = ''
  @Trace wrong: boolean = false
  @Trace unlocked: boolean = false
  @Trace prompt: boolean = false
  @Trace loading: boolean = false
  @Trace ready: boolean = false
  @Trace missingPin: boolean = false
  private checking: boolean = false
  private disposed: boolean = false
  private service?: PinUnlockService

  entry(): PinEntry {
    const digits: string[] = []
    for (let i = 0; i < this.size; i++) digits.push(this.value.charAt(i))
    return { digits: digits }
  }

  async initialize(service?: PinUnlockService): Promise<void> {
    this.service = service
    this.disposed = false
    this.ready = false
    this.value = ''
    if (!service) { this.missingPin = true; this.prompt = true; return }
    try {
      const state = await service.load()
      if (this.disposed) return
      this.size = state.size
      this.remaining = Math.max(0, state.remaining)
      this.biometric = state.biometric
      this.missingPin = state.size <= 0
      this.ready = !this.missingPin && this.remaining > 0
      this.prompt = !this.ready
      if (this.ready && this.biometric) await this.authenticate('Biometric authentication is unavailable')
    } catch (_error) {
      if (this.disposed) return
      this.missingPin = true
      this.prompt = true
    }
  }

  cancellable(): boolean { return !this.missingPin && this.remaining > 0 }
  press(key: string): void { this.change(key === 'back' ? this.value.slice(0, -1) : this.value + key) }

  change(input: string): void {
    if (this.checking || !this.ready || this.loading || this.prompt || this.biometricError || this.unlocked) return
    this.value = input.replace(/[^0-9]/g, '').slice(0, this.size)
    if (this.value.length === this.size) void this.verify(this.value)
  }

  private async verify(pin: string): Promise<void> {
    this.checking = true
    try {
      const result = await this.service?.verify(pin)
      if (this.disposed) return
      this.value = ''
      if (result?.success) {
        this.wrong = false
        this.remaining = result.remaining
        this.unlocked = true
      } else {
        this.wrong = true
        this.remaining = Math.max(0, result?.remaining ?? this.remaining - 1)
        this.prompt = this.remaining === 0
      }
    } catch (_error) {
      if (this.disposed) return
      this.value = ''
      this.wrong = true
      this.remaining = Math.max(0, this.remaining - 1)
      this.prompt = this.remaining === 0
    } finally { this.checking = false }
  }

  async authenticate(disabledMessage: string): Promise<void> {
    if (!this.biometric || this.prompt || this.loading || this.checking || this.unlocked || !this.service) return
    try {
      const result = await this.service.authenticate()
      if (this.disposed) return
      if (result === 'success') this.unlocked = true
      else if (result === 'disabled') this.biometricError = disabledMessage
    } catch (_error) { if (!this.disposed) this.biometricError = disabledMessage }
  }

  async signOut(): Promise<void> {
    if (!this.service || this.loading) return
    this.prompt = false
    this.loading = true
    try { await this.service.signOutAll() }
    catch (_error) { if (!this.disposed) this.prompt = true }
    finally { if (!this.disposed) this.loading = false }
  }

  dispose(): void { this.disposed = true; this.value = '' }
}
