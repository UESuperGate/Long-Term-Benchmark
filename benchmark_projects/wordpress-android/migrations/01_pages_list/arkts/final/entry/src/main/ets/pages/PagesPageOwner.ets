import {
  DemoPagesPersistentInput,
  DemoPagesService,
  PageRecord,
  PagesController,
  PagesPersistentInputLeaf,
  PagesServiceLeaf,
  PagesStore
} from '../features/PagesController';

export interface SearchClock { settle(milliseconds: number): Promise<void>; }
export class RealSearchClock implements SearchClock {
  settle(milliseconds: number): Promise<void> { return new Promise<void>((resolve) => setTimeout(resolve, milliseconds)); }
}
export class PagesPageOwner {
  public revision: number = 0;
  private searchGeneration: number = 0;
  private clock: SearchClock;
  readonly ownerId: string;
  readonly controllerId: string;
  readonly controller: PagesController;
  private lifecycle: Promise<void> = Promise.resolve();

  constructor(ownerId: string, controllerId: string, service: PagesServiceLeaf,
    persistentInput: PagesPersistentInputLeaf, clock: SearchClock = new RealSearchClock()) {
    this.clock = clock;
    this.ownerId = ownerId;
    this.controllerId = controllerId;
    this.controller = new PagesController(service, persistentInput);
  }

  aboutToAppear(): void { this.lifecycle = this.controller.open(); }
  waitUntilReady(): Promise<void> { return this.lifecycle; }
  store(): PagesStore { return this.controller.store; }
  async refresh(): Promise<boolean> { const value = await this.controller.refresh(); this.revision++; return value; }
  async retryRefresh(): Promise<boolean> { const value = await this.controller.retryRefresh(); this.revision++; return value; }
  openSearch(): void { this.controller.openSearch(); this.revision++; }
  async updateSearch(query: string, _settledForMs: number = 0): Promise<boolean> {
    const generation = ++this.searchGeneration;
    await this.controller.updateSearch(query, 0);
    this.revision++;
    if (query.length < 3) return false;
    await this.clock.settle(250);
    if (generation !== this.searchGeneration || !this.store().searchActive) return false;
    const result = await this.controller.updateSearch(query, 250);
    this.revision++;
    return result;
  }
  async closeSearch(): Promise<void> { this.searchGeneration++; await this.controller.closeSearch(); this.revision++; }
  async selectAuthor(selection: string): Promise<void> { await this.controller.selectAuthor(selection); this.revision++; }
  openMenu(pageId: number): void { this.controller.openMenu(pageId); this.revision++; }
  chooseTrash(pageId: number): void { this.controller.chooseTrash(pageId); this.revision++; }
  async confirmTrash(): Promise<boolean> { const value = await this.controller.confirmTrash(); this.revision++; return value; }
  async retryTrash(): Promise<boolean> { const value = await this.controller.retryTrash(); this.revision++; return value; }
  page(pageId: number): PageRecord | undefined {
    const row = this.controller.store.rows.find(candidate => candidate.page.id === pageId);
    return row === undefined ? undefined : row.page;
  }
}

export class PagesPageRuntime {
  private static clock: SearchClock = new RealSearchClock();
  private static service: PagesServiceLeaf = new DemoPagesService();
  private static persistentInput: PagesPersistentInputLeaf = new DemoPagesPersistentInput();
  private static current?: PagesPageOwner;
  private static generation: number = 0;

  static configure(service: PagesServiceLeaf, persistentInput: PagesPersistentInputLeaf, clock: SearchClock = new RealSearchClock()): void {
    PagesPageRuntime.clock = clock;
    PagesPageRuntime.service = service;
    PagesPageRuntime.persistentInput = persistentInput;
    PagesPageRuntime.current = undefined;
    PagesPageRuntime.generation = 0;
  }

  static createOwner(): PagesPageOwner {
    PagesPageRuntime.generation += 1;
    const suffix = PagesPageRuntime.generation.toString();
    const owner = new PagesPageOwner(`pages-owner-${suffix}`, `pages-controller-${suffix}`,
      PagesPageRuntime.service, PagesPageRuntime.persistentInput, PagesPageRuntime.clock);
    PagesPageRuntime.current = owner;
    return owner;
  }

  static currentOwner(): PagesPageOwner {
    const owner = PagesPageRuntime.current;
    if (owner === undefined) throw new Error('Pages page owner is not mounted');
    return owner;
  }

  static async waitForOwner(attempt: number = 0): Promise<PagesPageOwner> {
    const owner = PagesPageRuntime.current;
    if (owner !== undefined) return owner;
    if (attempt >= 80) throw new Error('Pages page owner mount timed out');
    await new Promise<void>((resolve) => { setTimeout(() => resolve(), 25); });
    return PagesPageRuntime.waitForOwner(attempt + 1);
  }

  static ownerGeneration(): number { return PagesPageRuntime.generation; }
}
