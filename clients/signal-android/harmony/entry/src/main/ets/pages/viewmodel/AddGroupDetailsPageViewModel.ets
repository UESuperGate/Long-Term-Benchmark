@ObservedV2
export class AddGroupDetailsPageViewModel {
  @Trace name: string = '';
  @Trace creating: boolean = false;

  setName(value: string): void {
    this.name = value;
  }

  canCreate(): boolean {
    return !this.creating && this.name.trim().length > 0;
  }
}
