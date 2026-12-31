@ObservedV2
export class PaymentsPageViewModel {
  // TODO(data-layer): derive availability and activation from the payments store.
  @Trace enabled: boolean = false;
  @Trace activating: boolean = false;
}
