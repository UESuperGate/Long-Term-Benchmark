@ObservedV2
export class CreateProfilePageViewModel {
  // TODO(data-layer): load the profile and persist changes through the profile service.
  @Trace givenName: string = '';
  @Trace familyName: string = '';

  isValid(): boolean {
    return this.givenName.trim().length > 0;
  }
}
