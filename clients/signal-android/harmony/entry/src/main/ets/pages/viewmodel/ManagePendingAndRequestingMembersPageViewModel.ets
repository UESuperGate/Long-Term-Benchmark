@ObservedV2
export class ManagePendingAndRequestingMembersPageViewModel {
  // TODO(data-layer): replace initial empty lists with group invite and request state.
  @Trace requestsEmpty: boolean = true
  @Trace ownInvitesEmpty: boolean = true
  @Trace otherInvitesEmpty: boolean = true
}
