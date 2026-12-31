@ObservedV2
export class FindByPageViewModel {
  @Trace mode: string = 'USERNAME';
  @Trace entry: string = '';
  // STATE-CONST: Lookup is not connected until the recipient service is migrated.
  @Trace isLookupInProgress: boolean = false;

  setEntry(value: string): void {
    this.entry = this.mode === 'PHONE_NUMBER' ? value.replace(/[^0-9]/g, '') : value;
  }
}
