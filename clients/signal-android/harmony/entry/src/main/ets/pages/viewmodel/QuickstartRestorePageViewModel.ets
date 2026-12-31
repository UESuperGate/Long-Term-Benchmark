@ObservedV2
export class QuickstartRestorePageViewModel {
  // TODO(data-layer): Connect storage authorization and restore progress events.
  @Trace status: Resource = $r('app.string.quickstart_restore_restoring')
}
