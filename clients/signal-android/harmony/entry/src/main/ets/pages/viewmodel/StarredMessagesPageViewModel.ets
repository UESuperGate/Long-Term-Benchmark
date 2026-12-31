export interface StarredMessageItem {
  id: string;
  threadId: string;
  text: string;
}

@ObservedV2
export class StarredMessagesPageViewModel {
  // TODO(data-layer): replace the mock empty result with the starred-message flow.
  @Trace state: string = 'loading';
  @Trace messages: StarredMessageItem[] = [];
  threadId: string = '';

  load(threadId: string): void {
    this.threadId = threadId;
    this.state = this.messages.length === 0 ? 'empty' : 'loaded';
  }

  unstar(id: string): void {
    // TODO(data-layer): persist the unstar operation and surface errors.
    this.messages = this.messages.filter((item: StarredMessageItem) => item.id !== id);
    if (this.messages.length === 0) this.state = 'empty';
  }
}
