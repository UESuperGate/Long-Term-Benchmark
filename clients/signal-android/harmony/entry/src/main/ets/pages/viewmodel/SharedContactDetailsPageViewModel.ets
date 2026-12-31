import { SharedContactCard, sharedContactFromRaw } from '../../contacts/SharedContactTypes';

@ObservedV2
export class SharedContactDetailsPageViewModel {
  @Trace contact: SharedContactCard | undefined = undefined;
  @Trace loading: boolean = true;

  async load(raw: object | undefined): Promise<void> {
    this.loading = true;
    this.contact = sharedContactFromRaw(raw);
    this.loading = false;
  }

  showMessage(recipientId: string | undefined): boolean {
    return recipientId !== undefined && recipientId.length > 0;
  }

  copyLines(lines: string[]): void {
    const text = lines.filter((line) => line.length > 0).join('\n');
    if (text.length > 0) {
      console.info(`[SharedContact] copy ${text.length} chars`);
    }
  }
}