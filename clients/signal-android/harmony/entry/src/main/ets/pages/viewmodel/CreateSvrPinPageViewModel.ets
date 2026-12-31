@ObservedV2
export class CreateSvrPinPageViewModel {
  @Trace pin: string = '';
  @Trace alphanumeric: boolean = false;
  @Trace weak: boolean = false;
  @Trace isPinChange: boolean = false;
  // TODO(data-layer): derive menu visibility from SignalStore.
  @Trace canDisable: boolean = true;

  toggleKeyboard(): void {
    this.alphanumeric = !this.alphanumeric;
    this.pin = '';
    this.weak = false;
  }

  canContinue(): boolean { return this.pin.length >= 4; }

  validate(): boolean {
    const value = this.pin.trim();
    if (!this.canContinue() || value.length === 0) return false;
    if (!/^\d+$/.test(value)) return true;
    let ascending = true;
    let descending = true;
    let repeated = true;
    for (let i = 1; i < value.length; i++) {
      const diff = value.charCodeAt(i) - value.charCodeAt(i - 1);
      if (diff !== 1) ascending = false;
      if (diff !== -1) descending = false;
      if (diff !== 0) repeated = false;
    }
    this.weak = ascending || descending || repeated;
    if (this.weak) this.pin = '';
    return !this.weak;
  }
}
