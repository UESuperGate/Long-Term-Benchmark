@ObservedV2
export class PluginDetailPageViewModel {
  @Trace slug: string = '';
  @Trace pluginName: string = '';
  @Trace loading: boolean = true;
  @Trace operationInFlight: boolean = false;
  @Trace errorToast: string = '';
  @Trace expandedSection: string = '';
  @Trace showVersionDialog: boolean = false;
  @Trace showRemoveDialog: boolean = false;
  @Trace pendingActive: boolean = false;
  @Trace pendingAutoupdate: boolean = false;
}