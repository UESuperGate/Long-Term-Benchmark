@ObservedV2
export class SingleContactSelectionPageViewModel {
  @Trace query: string = '';
  @Trace usePhoneKeyboard: boolean = false;

  setQuery(value: string): void { this.query = value; }
  toggleKeyboard(): void { this.usePhoneKeyboard = !this.usePhoneKeyboard; }
}
