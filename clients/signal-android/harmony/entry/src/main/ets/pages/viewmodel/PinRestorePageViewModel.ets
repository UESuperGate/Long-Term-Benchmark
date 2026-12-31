@ObservedV2
export class PinRestorePageViewModel {
  @Trace pin: string = '';
  @Trace alphanumeric: boolean = false;
  // STATE-CONST: SVR response integration supplies incorrect-PIN state in the logic stage.
  @Trace incorrect: boolean = false;
  @Trace message: number = 0;

  toggleKeyboard(): void { this.alphanumeric = !this.alphanumeric; }

  submit(): void {
    const length = this.pin.trim().length;
    if (length === 0) this.message = 1;
    else if (length < 4) this.message = 2;
    else {
      // TODO(data-layer): submit to SVR and map success, incorrect PIN, lock, and network responses.
      this.message = 3;
    }
    this.pin = '';
  }
}
