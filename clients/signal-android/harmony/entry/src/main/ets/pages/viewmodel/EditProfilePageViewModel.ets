@ObservedV2
export class EditProfilePageViewModel {
  // TODO(data-layer): load the current profile, username and edit permissions.
  @Trace profileName: string = '';
  @Trace about: string = '';
  @Trace username: string = '';
  @Trace canEdit: boolean = true;
}
