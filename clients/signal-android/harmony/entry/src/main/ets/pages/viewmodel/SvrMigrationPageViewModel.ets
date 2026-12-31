@ObservedV2
export class SvrMigrationPageViewModel {
  // TODO(data-layer): read the registration lock and existing PIN from SignalStore.
  @Trace registrationLockEnabled: boolean = false;
  @Trace hasPin: boolean = false;
  @Trace isLocked: boolean = false;
}
