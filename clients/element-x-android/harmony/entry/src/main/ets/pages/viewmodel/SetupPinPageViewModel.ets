import { PinEntry } from '../../components/PinEntryTextField/PinEntryTextFieldModels'

export type SetupPinFailure = 'forbidden' | 'mismatch' | 'storage' | ''

export interface SetupPinParams {
  createPin?: (pin: string) => Promise<void>
  onPinCreated?: () => void
}

@ObservedV2
export class SetupPinPageViewModel {
  // TODO(data-layer) Read LockScreenConfig.PIN_SIZE and FORBIDDEN_PIN_CODES from the lock screen service.
  @Trace pinSize: number = 4
  @Trace choosePin: string = ''
  @Trace confirmPin: string = ''
  @Trace isConfirmationStep: boolean = false
  @Trace failure: SetupPinFailure = ''
  @Trace awaitingPersistence: boolean = false
  private confirmationTimer: number = -1
  private createPin?: (pin: string) => Promise<void>
  private onPinCreated?: () => void
  private operationId: number = 0

  load(params?: SetupPinParams): void {
    this.createPin = params?.createPin
    this.onPinCreated = params?.onPinCreated
  }

  activeEntry(): PinEntry {
    const value = this.isConfirmationStep ? this.confirmPin : this.choosePin
    const digits: string[] = []
    for (let i = 0; i < this.pinSize; i++) digits.push(value.charAt(i))
    return { digits: digits }
  }

  change(text: string): void {
    if (this.failure || this.awaitingPersistence) return
    const value = text.replace(/[^0-9]/g, '').slice(0, this.pinSize)
    if (this.isConfirmationStep) {
      this.confirmPin = value
      if (value.length === this.pinSize) {
        if (value === this.choosePin) {
          if (!this.createPin) { this.failure = 'storage'; return }
          this.awaitingPersistence = true
          const operation = ++this.operationId
          this.createPin(value).then(() => {
            if (operation !== this.operationId) return
            this.choosePin = ''
            this.confirmPin = ''
            this.awaitingPersistence = false
            this.onPinCreated?.()
          }).catch((error: Error) => {
            if (operation !== this.operationId) return
            console.error(`PIN persistence failed: ${error.message}`)
            this.awaitingPersistence = false
            this.failure = 'storage'
          })
        } else {
          this.failure = 'mismatch'
        }
      }
    } else {
      this.choosePin = value
      if (value.length === this.pinSize) {
        if (value === '0000' || value === '1234') {
          this.failure = 'forbidden'
        } else {
          if (this.confirmationTimer >= 0) clearTimeout(this.confirmationTimer)
          this.confirmationTimer = setTimeout(() => {
            this.isConfirmationStep = true
            this.confirmationTimer = -1
          }, 100)
        }
      }
    }
  }

  clearFailure(): void {
    if (this.failure === 'mismatch' || this.failure === 'storage') {
      this.choosePin = ''
      this.confirmPin = ''
    } else if (this.failure === 'forbidden') {
      this.choosePin = ''
    }
    this.isConfirmationStep = false
    this.failure = ''
  }

  dispose(): void {
    this.operationId += 1
    if (this.confirmationTimer >= 0) clearTimeout(this.confirmationTimer)
    this.confirmationTimer = -1
    this.choosePin = ''
    this.confirmPin = ''
  }
}
