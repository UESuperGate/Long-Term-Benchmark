@ObservedV2
export class DomainRegistrationResultPageViewModel {
  @Trace domainName: string = '';
  @Trace email: string = '';

  initialize(domainName: string, email: string): void {
    this.domainName = domainName;
    this.email = email;
  }
}