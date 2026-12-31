@ObservedV2
export class PassphraseChangePageViewModel {
  @Trace oldPassphrase: string = ''
  @Trace newPassphrase: string = ''
  @Trace repeatPassphrase: string = ''
  @Trace error: number = 0
  // TODO(data-layer): Replace this default with the stored passphrase-disabled setting.
  @Trace passphraseDisabled: boolean = false

  validate(): boolean {
    this.error = 0
    if (this.newPassphrase !== this.repeatPassphrase) {
      this.newPassphrase = ''
      this.repeatPassphrase = ''
      this.error = 1
      return false
    }
    if (this.newPassphrase.length === 0) {
      this.error = 2
      return false
    }
    return true
  }
}
