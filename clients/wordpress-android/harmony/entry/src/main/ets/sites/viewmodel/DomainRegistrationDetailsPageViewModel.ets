export interface DomainPickerOption {
  code: string;
  name: string;
}

@ObservedV2
export class DomainRegistrationDetailsPageViewModel {
  @Trace firstName: string = '';
  @Trace lastName: string = '';
  @Trace organization: string = '';
  @Trace email: string = '';
  @Trace phonePrefix: string = '';
  @Trace phone: string = '';
  @Trace address1: string = '';
  @Trace address2: string = '';
  @Trace city: string = '';
  @Trace postalCode: string = '';
  @Trace country: string = '';
  @Trace countryCode: string = '';
  @Trace state: string = '';
  @Trace stateCode: string = '';
  @Trace privacy: boolean = true;
  @Trace countries: DomainPickerOption[] = [];
  @Trace states: DomainPickerOption[] = [];
  @Trace formLoading: boolean = false;
  @Trace stateLoading: boolean = false;
  @Trace registerLoading: boolean = false;
  @Trace registerEnabled: boolean = false;
  @Trace submitted: boolean = false;
  @Trace error: boolean = false;

  isMissing(value: string): boolean { return this.submitted && value.length === 0; }
  isValid(): boolean {
    this.submitted = true;
    return [this.firstName, this.lastName, this.email, this.phonePrefix, this.phone,
      this.country, this.address1, this.city, this.postalCode].every((value: string) => value.length > 0);
  }
  selectCountry(option: DomainPickerOption): void {
    if (this.countryCode !== option.code) {
      this.country = option.name;
      this.countryCode = option.code;
      this.state = '';
      this.stateCode = '';
      this.states = [];
      this.phonePrefix = option.code.length > 0 ? `+${option.code}` : this.phonePrefix;
      this.registerEnabled = this.states.length > 0 || option.code.length > 0;
    }
  }
}
