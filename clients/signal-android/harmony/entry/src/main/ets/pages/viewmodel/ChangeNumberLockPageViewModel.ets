@ObservedV2
export class ChangeNumberLockPageViewModel {
  // TODO(data-layer): reattempt the pending change and update this state from its result.
  @Trace status: string = 'checking';

  retry(): void {
    this.status = 'checking';
  }
}
