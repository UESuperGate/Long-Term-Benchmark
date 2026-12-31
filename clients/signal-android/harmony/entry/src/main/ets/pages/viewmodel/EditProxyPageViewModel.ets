@ObservedV2
export class EditProxyPageViewModel {
  // TODO(data-layer): initialize from Signal proxy preferences.
  @Trace enabled: boolean = false;
  @Trace host: string = '';
  @Trace savedHost: string = '';
  @Trace status: string = '';
  @Trace saving: boolean = false;
  @Trace dialog: string = '';

  toggle(enabled: boolean): void {
    this.enabled = enabled;
    if (!enabled) { this.status = ''; }
  }

  save(): void {
    if (this.host.length === 0) {
      this.toggle(false);
      return;
    }
    // TODO(data-layer): persist and test the proxy before choosing success or failure.
    this.saving = true;
  }
}
