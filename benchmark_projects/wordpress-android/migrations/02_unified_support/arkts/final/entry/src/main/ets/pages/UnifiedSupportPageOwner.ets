import {
  AttachmentLeaf,
  DemoAttachmentLeaf,
  DemoNetworkLeaf,
  DemoSupportService,
  DetailAffordance,
  NetworkLeaf,
  SupportConversation,
  SupportServiceLeaf,
  UnifiedSupportController,
  UnifiedSupportStore
} from '../features/UnifiedSupportController';

export interface RenderedAffordance {
  id: number;
  composer: string;
  typingIndicatorSupported: boolean;
  closedBanner: boolean;
}

export class UnifiedSupportPageOwner {
  revision: number = 0;
  private sending: Promise<boolean> = Promise.resolve(false);
  readonly ownerId: string;
  readonly controllerId: string;
  readonly controller: UnifiedSupportController;
  private lifecycle: Promise<boolean> = Promise.resolve(true);

  constructor(ownerId: string, controllerId: string, controller: UnifiedSupportController) {
    this.ownerId = ownerId;
    this.controllerId = controllerId;
    this.controller = controller;
  }

  aboutToAppear(): void { this.lifecycle = this.controller.open(); }
  async waitUntilReady(): Promise<void> { await this.lifecycle; }
  store(): UnifiedSupportStore { return this.controller.store; }
  async retryConversations(): Promise<boolean> { const result = await this.controller.retry(); this.revision++; return result; }
  async openConversation(id: number): Promise<boolean> { const result = await this.controller.openConversation(id); this.revision++; return result; }
  createBotConversation(): void { this.controller.createNewBotConversation(); this.revision++; }
  updateDraft(message: string): void { this.controller.updateDraft(message); this.revision++; }
  updateAttachments(values: string[]): void { this.controller.updateAttachments(values); this.revision++; }
  setIncludeAppLogs(value: boolean): void { this.controller.setIncludeAppLogs(value); this.revision++; }
  setReplySheetVisible(value: boolean): void { this.controller.setReplySheetVisible(value); this.revision++; }
  sendReply(message: string): Promise<boolean> {
    this.sending = this.controller.sendReply(message); this.revision++; return this.sending;
  }
  waitForSend(): Promise<boolean> { return this.sending; }
  back(): void { this.controller.store.selected = undefined; this.revision++; }

  private renderedDetails: RenderedAffordance[] = [];
  recordRenderedDetail(composer: string, typing: boolean, closed: boolean): void {
    const selected = this.store().selected;
    if (selected === undefined) return;
    const rendered: RenderedAffordance = { id: selected.id, composer: composer, typingIndicatorSupported: typing, closedBanner: closed };
    const index = this.renderedDetails.findIndex((row: RenderedAffordance) => row.id === selected.id);
    if (index >= 0) this.renderedDetails[index] = rendered;
    else this.renderedDetails.push(rendered);
  }
  renderedAffordances(): RenderedAffordance[] { return this.renderedDetails.slice(); }

}

export class UnifiedSupportPageRuntime {
  private static service: SupportServiceLeaf = new DemoSupportService();
  private static network: NetworkLeaf = new DemoNetworkLeaf();
  private static attachments: AttachmentLeaf = new DemoAttachmentLeaf();
  private static retainedController?: UnifiedSupportController;
  private static retainedControllerId: string = 'support-controller-1';
  private static current?: UnifiedSupportPageOwner;
  private static generation: number = 0;

  static configure(service: SupportServiceLeaf, network: NetworkLeaf, attachments: AttachmentLeaf): void {
    UnifiedSupportPageRuntime.service = service;
    UnifiedSupportPageRuntime.network = network;
    UnifiedSupportPageRuntime.attachments = attachments;
    UnifiedSupportPageRuntime.retainedController = undefined;
    UnifiedSupportPageRuntime.current = undefined;
    UnifiedSupportPageRuntime.generation = 0;
    UnifiedSupportPageRuntime.retainedControllerId = 'support-controller-1';
  }

  static createOwner(): UnifiedSupportPageOwner {
    if (UnifiedSupportPageRuntime.retainedController === undefined) {
      UnifiedSupportPageRuntime.retainedController = new UnifiedSupportController(UnifiedSupportPageRuntime.service,
        UnifiedSupportPageRuntime.network, UnifiedSupportPageRuntime.attachments);
    }
    UnifiedSupportPageRuntime.generation += 1;
    const owner = new UnifiedSupportPageOwner(`support-owner-${UnifiedSupportPageRuntime.generation}`,
      UnifiedSupportPageRuntime.retainedControllerId, UnifiedSupportPageRuntime.retainedController);
    UnifiedSupportPageRuntime.current = owner;
    return owner;
  }

  static currentOwner(): UnifiedSupportPageOwner {
    const owner = UnifiedSupportPageRuntime.current;
    if (owner === undefined) throw new Error('Unified Support page owner is not mounted');
    return owner;
  }

  static async waitForOwner(attempt: number = 0): Promise<UnifiedSupportPageOwner> {
    const owner = UnifiedSupportPageRuntime.current;
    if (owner !== undefined) return owner;
    if (attempt >= 80) throw new Error('Unified Support page owner mount timed out');
    await new Promise<void>((resolve) => { setTimeout(() => resolve(), 25); });
    return UnifiedSupportPageRuntime.waitForOwner(attempt + 1);
  }

  static async waitForOwnerAfter(previousOwnerId: string, attempt: number = 0): Promise<UnifiedSupportPageOwner> {
    const owner = UnifiedSupportPageRuntime.current;
    if (owner !== undefined && owner.ownerId !== previousOwnerId) return owner;
    if (attempt >= 80) throw new Error('Unified Support replacement page owner mount timed out');
    await new Promise<void>((resolve) => { setTimeout(() => resolve(), 25); });
    return UnifiedSupportPageRuntime.waitForOwnerAfter(previousOwnerId, attempt + 1);
  }

  static ownerGeneration(): number { return UnifiedSupportPageRuntime.generation; }
}
