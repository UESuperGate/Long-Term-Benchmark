import { AccountSnapshot, ConversationRecord, DiagnosticRecord, DomainDraft, DomainRecord, DomainSuggestion, FaqContent, Load, MigrationProvider, MigrationSnapshot, PageAction, PageRecord, PageStatus, Scope, SiteRecord, StatsPreference, StatsRecord, SupportDraft } from './MigrationContract';

export interface MigrationViewState {
  sites: Load<SiteRecord[]>;
  selected: Scope | null;
  siteQuery: string;
  pinnedLocalIds: number[];
  pages: Load<PageRecord[]>;
  pageStatus: PageStatus;
  pageQuery: string;
  pageNextCursor: string | null;
  pageBusy: boolean;
  support: Load<ConversationRecord[]>;
  supportDraft: SupportDraft | null;
  supportSending: boolean;
  faq: Load<FaqContent>;
  diagnostics: DiagnosticRecord[];
  stats: Load<StatsRecord>;
  statsWindow: string;
  statsCard: string;
  statsPreference: StatsPreference;
  domains: Load<DomainRecord[]>;
  domainQuery: string;
  domainResults: Load<DomainSuggestion[]>;
  domainDraft: DomainDraft | null;
  domainBusy: boolean;
  primaryCandidate: string | null;
  actionError: string | null;
}

function emptyLoad<T>(): Load<T> {
  return { phase: 'idle', data: null, stale: false, error: null };
}

function errorText(error: Error): string {
  return error.message.length > 0 ? error.message : 'Request failed';
}

function sameScope(a: Scope | null, b: Scope): boolean {
  return a !== null && a.accountId === b.accountId && a.siteId === b.siteId && a.localId === b.localId;
}

function cloneScope(scope: Scope): Scope {
  return { accountId: scope.accountId, siteId: scope.siteId, localId: scope.localId };
}

function validDate(value: string): boolean {
  if (value.length !== 10 || value.charAt(4) !== '-' || value.charAt(7) !== '-') return false;
  const date = new Date(value + 'T00:00:00Z');
  return !isNaN(date.getTime()) && date.toISOString().slice(0, 10) === value;
}

function validStatsWindow(window: string): boolean {
  const delimiter = window.indexOf(':');
  if (delimiter < 0) return false;
  const kind = window.slice(0, delimiter);
  const value = window.slice(delimiter + 1);
  const today = new Date().toISOString().slice(0, 10);
  if (kind === 'custom') {
    const divider = value.indexOf('..');
    if (divider < 0) return false;
    const start = value.slice(0, divider);
    const end = value.slice(divider + 2);
    return validDate(start) && validDate(end) && start <= end && end <= today;
  }
  if (kind === 'month') return (value.length === 7 && validDate(value + '-01') && value <= today.slice(0, 7)) || (validDate(value) && value <= today);
  if (kind === 'year') return (value.length === 4 && validDate(value + '-01-01') && value <= today.slice(0, 4)) || (validDate(value) && value <= today);
  return (kind === 'day' || kind === 'week') && validDate(value) && value <= today;
}

export class MigrationController {
  private sitesLoad: Load<SiteRecord[]> = emptyLoad<SiteRecord[]>();
  private selectedScope: Scope | null = null;
  private siteQuery: string = '';
  private pinnedLocalIds: number[] = [];
  private pagesLoad: Load<PageRecord[]> = emptyLoad<PageRecord[]>();
  private pageStatus: PageStatus = 'published';
  private pageQuery: string = '';
  private pageNextCursor: string | null = null;
  private pageLoadedStatus: PageStatus | null = null;
  private pageLoadedQuery: string = '';
  private pageBusy: boolean = false;
  private supportLoad: Load<ConversationRecord[]> = emptyLoad<ConversationRecord[]>();
  private supportDraft: SupportDraft | null = null;
  private supportSending: boolean = false;
  private faqLoad: Load<FaqContent> = emptyLoad<FaqContent>();
  private diagnostics: DiagnosticRecord[] = [];
  private statsLoad: Load<StatsRecord> = emptyLoad<StatsRecord>();
  private statsWindow: string = 'day:' + new Date().toISOString().slice(0, 10);
  private statsCard: string = 'views';
  private statsPreference: StatsPreference = { window: '', visibleCards: ['views', 'visitors', 'sources', 'posts'] };
  private domainsLoad: Load<DomainRecord[]> = emptyLoad<DomainRecord[]>();
  private domainQuery: string = '';
  private domainResultsLoad: Load<DomainSuggestion[]> = emptyLoad<DomainSuggestion[]>();
  private domainDraft: DomainDraft | null = null;
  private domainBusy: boolean = false;
  private primaryCandidate: string | null = null;
  private actionError: string | null = null;
  private generation: number = 0;
  private sitesGeneration: number = 0;
  private pagesGeneration: number = 0;
  private supportGeneration: number = 0;
  private statsGeneration: number = 0;
  private domainsGeneration: number = 0;
  private searchGeneration: number = 0;
  private mutationLocks: Set<string> = new Set<string>();

  constructor(private provider: MigrationProvider, private accountId: string, private changed: () => void) {}

  private publish(): void { this.changed(); }

  private account(snapshot: MigrationSnapshot): AccountSnapshot | null {
    for (let account of snapshot.accounts) if (account.accountId === this.accountId) return account;
    return null;
  }

  private siteByLocalId(sites: SiteRecord[], localId: number): SiteRecord | null {
    for (let site of sites) if (site.localId === localId && site.accountId === this.accountId && site.accessible) return site;
    return null;
  }

  private siteForScope(): SiteRecord | null {
    if (this.selectedScope === null || this.sitesLoad.data === null) return null;
    return this.siteByLocalId(this.sitesLoad.data, this.selectedScope.localId);
  }

  private resetSiteState(): void {
    this.generation += 1;
    this.pagesGeneration += 1;
    this.supportGeneration += 1;
    this.statsGeneration += 1;
    this.domainsGeneration += 1;
    this.searchGeneration += 1;
    this.pagesLoad = emptyLoad<PageRecord[]>();
    this.pageNextCursor = null;
    this.pageLoadedStatus = null;
    this.pageLoadedQuery = '';
    this.pageBusy = false;
    this.supportLoad = emptyLoad<ConversationRecord[]>();
    this.supportDraft = null;
    this.supportSending = false;
    this.statsLoad = emptyLoad<StatsRecord>();
    this.domainsLoad = emptyLoad<DomainRecord[]>();
    this.domainResultsLoad = emptyLoad<DomainSuggestion[]>();
    this.domainQuery = '';
    this.domainDraft = null;
    this.domainBusy = false;
    this.primaryCandidate = null;
    this.actionError = null;
    this.pageQuery = '';
    this.pageStatus = 'published';
    this.statsWindow = 'day:' + new Date().toISOString().slice(0, 10);
    this.statsCard = 'views';
    this.statsPreference = { window: '', visibleCards: ['views', 'visitors', 'sources', 'posts'] };
    this.restoreSitePreferences();
  }

  private restoreSitePreferences(): void {
    if (this.selectedScope === null) return;
    try {
      const data = this.provider.readScope(this.selectedScope);
      this.statsPreference = data.statsPreference;
      if (validStatsWindow(data.statsPreference.window)) this.statsWindow = data.statsPreference.window;
      this.domainDraft = data.domainDraft;
      if (data.domainDraft !== null) this.domainQuery = data.domainDraft.query;
      this.supportDraft = data.supportDraft;
    } catch (error) {
      this.actionError = errorText(error as Error);
    }
  }

  async initialize(): Promise<void> {
    let snapshot = this.provider.loadSnapshot();
    const account = this.account(snapshot);
    this.pinnedLocalIds = account === null ? [] : account.pinnedLocalIds.slice();
    this.sitesLoad = { phase: 'loading', data: account === null ? null : account.sites.slice(), stale: account !== null, error: null };
    this.publish();
    await this.refreshSites();
    const current = this.account(this.provider.loadSnapshot());
    if (current !== null && current.selectedLocalId !== null) this.selectSite(current.selectedLocalId);
  }

  async refreshSites(): Promise<void> {
    const token = ++this.sitesGeneration;
    this.sitesLoad = { phase: 'loading', data: this.sitesLoad.data, stale: this.sitesLoad.data !== null, error: null };
    this.publish();
    try {
      const sites = await this.provider.listSites(this.accountId);
      if (token !== this.sitesGeneration) return;
      const accessible: SiteRecord[] = [];
      for (let site of sites) if (site.accountId === this.accountId && site.accessible) accessible.push(site);
      this.sitesLoad = { phase: accessible.length === 0 ? 'empty' : 'ready', data: accessible, stale: false, error: null };
      const persisted = this.account(this.provider.loadSnapshot());
      if (this.selectedScope === null && persisted !== null && persisted.selectedLocalId !== null && this.siteByLocalId(accessible, persisted.selectedLocalId) === null) this.persistSelected(null);
      if (this.selectedScope !== null && this.siteByLocalId(accessible, this.selectedScope.localId) === null) {
        this.selectedScope = null;
        this.resetSiteState();
        this.persistSelected(null);
      }
      this.publish();
    } catch (error) {
      if (token !== this.sitesGeneration) return;
      this.sitesLoad = { phase: 'error', data: this.sitesLoad.data, stale: this.sitesLoad.data !== null, error: errorText(error as Error) };
      this.publish();
    }
  }

  private persistSelected(localId: number | null): void {
    const snapshot = this.provider.loadSnapshot();
    const account = this.account(snapshot);
    if (account === null) return;
    account.selectedLocalId = localId;
    if (localId !== null) {
      const recent: number[] = [localId];
      for (let id of account.recentLocalIds) if (id !== localId && recent.length < 10) recent.push(id);
      account.recentLocalIds = recent;
    }
    this.provider.saveSnapshot(snapshot);
  }

  async checkSiteAddress(host: string, remote: boolean): Promise<boolean> {
    if (!this.provider.checkSiteAddress) throw new Error('Address lookup unavailable');
    return this.provider.checkSiteAddress(this.accountId, host, remote);
  }
  async registerLocalSite(name: string, host: string, design: string = '', purpose: string = '', remote: boolean = false): Promise<boolean> {
    if (this.provider.registerLocalSite === undefined) {
      this.actionError = 'Site creation is unavailable'; this.publish(); return false;
    }
    const lock = this.accountId + ':registerLocalSite';
    if (this.mutationLocks.has(lock)) return false;
    this.mutationLocks.add(lock);
    this.actionError = null;
    try {
      const created = await this.provider.registerLocalSite(this.accountId, name, host, design, purpose, remote);
      if (created.accountId !== this.accountId || created.localId <= 0 || created.siteId <= 0)
        throw new Error('Invalid created site');
      // Registration commits identity, design and selection in a single private-file write.
      this.sitesGeneration++;
      const account = this.account(this.provider.loadSnapshot());
      if (account === null) throw new Error('Account unavailable');
      this.sitesLoad = { phase: 'ready', data: account.sites.filter((site: SiteRecord) => site.accessible),
        stale: false, error: null };
      this.selectedScope = { accountId: created.accountId, siteId: created.siteId, localId: created.localId };
      this.resetSiteState();
      this.siteQuery = '';
      this.publish();
      return true;
    } catch (error) {
      this.actionError = errorText(error as Error);
      this.publish();
      return false;
    } finally { this.mutationLocks.delete(lock); }
  }
  selectSite(localId: number): boolean {
    const sites = this.sitesLoad.data;
    if (sites === null) return false;
    const site = this.siteByLocalId(sites, localId);
    if (site === null) return false;
    if (this.selectedScope !== null && sameScope(this.selectedScope, site)) return true;
    const scope: Scope = { accountId: this.accountId, siteId: site.siteId, localId: site.localId };
    this.selectedScope = scope;
    this.resetSiteState();
    this.persistSelected(localId);
    this.publish();
    return true;
  }

  setSiteQuery(query: string): void { this.siteQuery = query; this.publish(); }

  togglePin(localId: number): void {
    if (this.sitesLoad.data === null || this.siteByLocalId(this.sitesLoad.data, localId) === null) return;
    const snapshot = this.provider.loadSnapshot();
    const account = this.account(snapshot);
    if (account === null) return;
    const pins: number[] = [];
    let present = false;
    for (let id of account.pinnedLocalIds) {
      if (id === localId) present = true;
      else pins.push(id);
    }
    if (!present) pins.unshift(localId);
    account.pinnedLocalIds = pins;
    this.provider.saveSnapshot(snapshot);
    this.pinnedLocalIds = pins.slice();
    this.publish();
  }

  async openPages(status: PageStatus = this.pageStatus): Promise<void> {
    this.pageStatus = status;
    this.pageQuery = '';
    await this.loadFirstPages();
  }

  async retryPages(): Promise<void> { await this.loadFirstPages(); }

  async searchPages(query: string): Promise<void> {
    this.pageQuery = query;
    await this.loadFirstPages();
  }

  private async loadFirstPages(): Promise<void> {
    const scope = this.selectedScope;
    if (scope === null) return;
    const token = ++this.pagesGeneration;
    const query = this.pageQuery;
    const status = this.pageStatus;
    const sameQuery = this.pagesLoad.data !== null && this.pageLoadedStatus === status && this.pageLoadedQuery === query;
    const previous = sameQuery ? this.pagesLoad.data : null;
    this.pageNextCursor = null;
    this.pagesLoad = { phase: 'loading', data: previous, stale: previous !== null, error: null };
    this.publish();
    try {
      const slice = await this.provider.listPages(scope, status, query, null);
      if (token !== this.pagesGeneration || !sameScope(this.selectedScope, scope) || query !== this.pageQuery || status !== this.pageStatus) return;
      this.pagesLoad = { phase: slice.items.length === 0 ? 'empty' : 'ready', data: slice.items, stale: false, error: null };
      this.pageLoadedStatus = status;
      this.pageLoadedQuery = query;
      this.pageNextCursor = slice.nextCursor;
      this.publish();
    } catch (error) {
      if (token !== this.pagesGeneration || !sameScope(this.selectedScope, scope)) return;
      this.pagesLoad = { phase: 'error', data: previous, stale: previous !== null, error: errorText(error as Error) };
      this.publish();
    }
  }

  async loadMorePages(): Promise<void> {
    const scope = this.selectedScope;
    const cursor = this.pageNextCursor;
    if (scope === null || cursor === null || this.pageBusy || this.pagesLoad.phase === 'loading') return;
    const token = this.pagesGeneration;
    const query = this.pageQuery;
    const status = this.pageStatus;
    this.pageBusy = true;
    this.publish();
    try {
      const slice = await this.provider.listPages(scope, status, query, cursor);
      if (token !== this.pagesGeneration || !sameScope(this.selectedScope, scope) || query !== this.pageQuery || status !== this.pageStatus) return;
      const merged: PageRecord[] = this.pagesLoad.data === null ? [] : this.pagesLoad.data.slice();
      for (let page of slice.items) {
        let found = false;
        for (let row of merged) if (row.id === page.id) found = true;
        if (!found) merged.push(page);
      }
      this.pagesLoad = { phase: merged.length === 0 ? 'empty' : 'ready', data: merged, stale: false, error: null };
      this.pageNextCursor = slice.nextCursor === cursor ? null : slice.nextCursor;
      this.actionError = null;
    } catch (error) {
      if (token === this.pagesGeneration && sameScope(this.selectedScope, scope)) this.actionError = errorText(error as Error);
    } finally {
      if (token === this.pagesGeneration && sameScope(this.selectedScope, scope)) { this.pageBusy = false; this.publish(); }
    }
  }

  async mutatePage(id: number, action: PageAction): Promise<void> {
    const scope = this.selectedScope;
    const site = this.siteForScope();
    if (scope === null || site === null) return;
    if (!site.capability.pagesWrite) { this.actionError = 'Page writing is unavailable'; this.publish(); return; }
    const lock = scope.accountId + ':' + scope.siteId + ':page:' + id + ':' + action;
    if (this.mutationLocks.has(lock)) return;
    this.mutationLocks.add(lock);
    this.pageBusy = true;
    this.actionError = null;
    this.publish();
    try {
      await this.provider.mutatePage(scope, id, action);
      if (sameScope(this.selectedScope, scope)) await this.loadFirstPages();
    } catch (error) {
      if (sameScope(this.selectedScope, scope)) { this.actionError = errorText(error as Error); this.publish(); }
    } finally {
      this.mutationLocks.delete(lock);
      if (sameScope(this.selectedScope, scope)) { this.pageBusy = false; this.publish(); }
    }
  }

  unavailableDrafts(): SupportDraft[] {
    const result: SupportDraft[] = [];
    const account = this.account(this.provider.loadSnapshot());
    if (account === null) return result;
    for (let data of account.siteData) {
      const draft = data.supportDraft;
      if (draft === null || draft.accountId !== this.accountId || draft.siteId !== data.siteId || !draft.body.trim()) continue;
      const active = account.sites.some((site: SiteRecord): boolean =>
        site.siteId === data.siteId && site.accessible && site.capability.supportTickets);
      if (!active) result.push(draft);
    }
    return result;
  }

  async openSupport(): Promise<void> {
    const scope = this.selectedScope;
    if (scope === null) { this.supportLoad = { phase: 'unavailable', data: null, stale: false, error: 'Select a site' }; this.publish(); return; }
    const site = this.siteForScope();
    if (site === null || !site.capability.supportTickets) { this.supportLoad = { phase: 'unavailable', data: null, stale: false, error: 'Support tickets are unavailable' }; this.publish(); return; }
    const token = ++this.supportGeneration;
    const previous = this.supportLoad.data;
    this.supportLoad = { phase: 'loading', data: previous, stale: previous !== null, error: null };
    this.publish();
    try {
      const rows = await this.provider.listConversations(scope);
      if (token !== this.supportGeneration || !sameScope(this.selectedScope, scope)) return;
      this.supportLoad = { phase: rows.length === 0 ? 'empty' : 'ready', data: rows, stale: false, error: null };
      this.publish();
    } catch (error) {
      if (token !== this.supportGeneration || !sameScope(this.selectedScope, scope)) return;
      this.supportLoad = { phase: 'error', data: previous, stale: previous !== null, error: errorText(error as Error) };
      this.publish();
    }
  }

  openSupportForm(): void {
    const scope = this.selectedScope;
    const site = this.siteForScope();
    if (scope === null || site === null || !site.capability.supportTickets) return;
    const saved = this.provider.readScope(scope).supportDraft;
    this.supportDraft = saved === null ? { accountId: scope.accountId, siteId: scope.siteId, body: '', attachLogs: false } : saved;
    this.actionError = null;
    this.publish();
  }

  setSupportDraft(body: string, attachLogs: boolean): void {
    const scope = this.selectedScope;
    if (scope === null || this.supportDraft === null) return;
    const draft: SupportDraft = { accountId: scope.accountId, siteId: scope.siteId, body: body, attachLogs: attachLogs };
    this.supportDraft = draft;
    this.saveSupportDraft(scope, draft);
    this.publish();
  }

  private saveSupportDraft(scope: Scope, draft: SupportDraft | null): void {
    const snapshot = this.provider.loadSnapshot();
    const account = this.account(snapshot);
    if (account === null) return;
    for (let data of account.siteData) if (data.siteId === scope.siteId) data.supportDraft = draft;
    this.provider.saveSnapshot(snapshot);
  }

  async submitTicket(): Promise<void> {
    const scope = this.selectedScope;
    const draft = this.supportDraft;
    const site = this.siteForScope();
    if (scope === null || draft === null || site === null || !site.capability.supportTickets || this.supportSending) return;
    if (draft.accountId !== scope.accountId || draft.siteId !== scope.siteId) { this.actionError = 'Confirm the current site'; this.publish(); return; }
    const body = draft.body.trim();
    if (body.length === 0) { this.actionError = 'Enter a question'; this.publish(); return; }
    const lock = scope.accountId + ':' + scope.siteId + ':ticket';
    if (this.mutationLocks.has(lock)) return;
    this.mutationLocks.add(lock);
    this.supportSending = true;
    this.actionError = null;
    this.publish();
    try {
      await this.provider.createTicket(scope, body, draft.attachLogs);
      this.saveSupportDraft(scope, null);
      if (sameScope(this.selectedScope, scope)) {
        this.supportDraft = null;
        await this.openSupport();
      }
    } catch (error) {
      if (sameScope(this.selectedScope, scope)) { this.actionError = errorText(error as Error); this.publish(); }
    } finally {
      this.mutationLocks.delete(lock);
      if (sameScope(this.selectedScope, scope)) { this.supportSending = false; this.publish(); }
    }
  }

  openFaq(categoryId: string): void {
    try {
      const content = this.provider.readFaq(categoryId);
      this.faqLoad = { phase: content.entries.length === 0 ? 'empty' : 'ready', data: content, stale: false, error: null };
    } catch (error) { this.faqLoad = { phase: 'error', data: null, stale: false, error: errorText(error as Error) }; }
    this.publish();
  }

  openDiagnostics(): void { this.diagnostics = this.provider.readDiagnostics(this.accountId); this.publish(); }

  async openStats(window: string = this.statsWindow, card: string = this.statsCard): Promise<void> {
    const scope = this.selectedScope;
    if (scope === null) return;
    const site = this.siteForScope();
    if (!validStatsWindow(window)) {
      this.actionError = 'Choose a valid date'; this.publish(); return;
    }
    this.statsWindow = window;
    this.statsCard = card;
    if (site === null || !site.capability.stats) { this.statsLoad = { phase: 'unavailable', data: null, stale: false, error: 'Stats are unavailable' }; this.publish(); return; }
    if (this.statsPreference.window !== window) this.setStatsPreference(window, this.statsPreference.visibleCards);
    const token = ++this.statsGeneration;
    const previous = this.statsLoad.data !== null && this.statsLoad.data.window === window && this.statsLoad.data.card === card ? this.statsLoad.data : null;
    this.statsLoad = { phase: 'loading', data: previous, stale: previous !== null, error: null };
    this.publish();
    try {
      const record = await this.provider.fetchStats(scope, window, card);
      if (token !== this.statsGeneration || !sameScope(this.selectedScope, scope) || this.statsWindow !== window || this.statsCard !== card) return;
      this.statsLoad = { phase: record.views === null && record.visitors === null && record.points.length === 0 ? 'empty' : 'ready', data: record, stale: false, error: null };
      this.publish();
    } catch (error) {
      if (token !== this.statsGeneration || !sameScope(this.selectedScope, scope)) return;
      this.statsLoad = { phase: 'error', data: previous, stale: previous !== null, error: errorText(error as Error) };
      this.publish();
    }
  }

  setStatsPreference(window: string, visibleCards: string[]): void {
    const scope = this.selectedScope;
    if (scope === null || !validStatsWindow(window)) return;
    const preference: StatsPreference = { window: window, visibleCards: visibleCards.slice() };
    const snapshot = this.provider.loadSnapshot();
    const account = this.account(snapshot);
    if (account === null) return;
    for (let data of account.siteData) if (data.siteId === scope.siteId) data.statsPreference = preference;
    this.provider.saveSnapshot(snapshot);
    this.statsPreference = preference;
    this.publish();
  }

  async openDomains(): Promise<void> {
    const scope = this.selectedScope;
    if (scope === null) return;
    const site = this.siteForScope();
    if (site === null || !site.capability.domains) { this.domainsLoad = { phase: 'unavailable', data: null, stale: false, error: 'Domains are unavailable' }; this.publish(); return; }
    if (this.domainQuery.trim().length > 0 && this.domainResultsLoad.phase === 'idle' && site.capability.domainRegister) {
      void this.searchDomains(this.domainQuery);
    }
    const token = ++this.domainsGeneration;
    const previous = this.domainsLoad.data;
    this.domainsLoad = { phase: 'loading', data: previous, stale: previous !== null, error: null };
    this.publish();
    try {
      const rows = await this.provider.listDomains(scope);
      if (token !== this.domainsGeneration || !sameScope(this.selectedScope, scope)) return;
      this.domainsLoad = { phase: rows.length === 0 ? 'empty' : 'ready', data: rows, stale: false, error: null };
      this.publish();
    } catch (error) {
      if (token !== this.domainsGeneration || !sameScope(this.selectedScope, scope)) return;
      this.domainsLoad = { phase: 'error', data: previous, stale: previous !== null, error: errorText(error as Error) };
      this.publish();
    }
  }

  async searchDomains(query: string): Promise<void> {
    const scope = this.selectedScope;
    if (scope === null) return;
    const changedQuery = this.domainQuery !== query;
    this.domainQuery = query;
    this.searchGeneration += 1;
    const token = this.searchGeneration;
    this.domainResultsLoad = query.trim().length === 0 ? emptyLoad<DomainSuggestion[]>() : { phase: 'loading', data: null, stale: false, error: null };
    if (this.domainDraft === null) this.domainDraft = { accountId: scope.accountId, siteId: scope.siteId, query: query, domain: '', contactName: '', email: '', address: '', termsAccepted: false };
    else {
      this.domainDraft.query = query;
      if (changedQuery) { this.domainDraft.domain = ''; this.domainDraft.termsAccepted = false; }
    }
      this.saveDomainDraft(scope, this.domainDraft);
    this.publish();
    if (query.trim().length === 0) return;
    try {
      const rows = await this.provider.searchDomains(scope, query);
      if (token !== this.searchGeneration || !sameScope(this.selectedScope, scope) || this.domainQuery !== query) return;
      this.domainResultsLoad = { phase: rows.length === 0 ? 'empty' : 'ready', data: rows, stale: false, error: null };
      this.publish();
    } catch (error) {
      if (token !== this.searchGeneration || !sameScope(this.selectedScope, scope)) return;
      this.domainResultsLoad = { phase: 'error', data: null, stale: false, error: errorText(error as Error) };
      this.publish();
    }
  }

  private saveDomainDraft(scope: Scope, draft: DomainDraft | null): void {
    const snapshot = this.provider.loadSnapshot();
    const account = this.account(snapshot);
    if (account === null) return;
    for (let data of account.siteData) if (data.siteId === scope.siteId) data.domainDraft = draft;
    this.provider.saveSnapshot(snapshot);
  }

  setDomainDraft(draft: DomainDraft): void {
    const scope = this.selectedScope;
    if (scope === null || draft.accountId !== scope.accountId || draft.siteId !== scope.siteId) return;
    if (this.domainDraft !== null && this.domainDraft.domain !== draft.domain) draft.termsAccepted = false;
    this.domainDraft = draft;
    this.saveDomainDraft(scope, draft);
    this.publish();
  }

  async registerDomain(): Promise<void> {
    const scope = this.selectedScope;
    const draft = this.domainDraft;
    const site = this.siteForScope();
    if (scope === null || draft === null || site === null || !site.capability.domainRegister || this.domainBusy) return;
    if (draft.accountId !== scope.accountId || draft.siteId !== scope.siteId) { this.actionError = 'Confirm the current site'; this.publish(); return; }
    if (draft.contactName.trim().length === 0) { this.actionError = 'Enter a contact name'; this.publish(); return; }
    if (!/^[^\s@]+@[^\s@]+\.[^\s@.]+$/.test(draft.email.trim())) { this.actionError = 'Enter a valid email address'; this.publish(); return; }
    if (draft.address.trim().length === 0) { this.actionError = 'Enter a contact address'; this.publish(); return; }
    if (!draft.termsAccepted) { this.actionError = 'Accept the terms'; this.publish(); return; }
    const lock = scope.accountId + ':' + scope.siteId + ':register:' + draft.domain;
    if (this.mutationLocks.has(lock)) return;
    this.mutationLocks.add(lock);
    this.domainBusy = true;
    this.actionError = null;
    this.publish();
    try {
      let displayed = false;
      let displayedPrice: string | null = null;
      let displayedCurrency: string | null = null;
      if (this.domainResultsLoad.phase === 'ready' && this.domainResultsLoad.data !== null) {
        for (let suggestion of this.domainResultsLoad.data) if (suggestion.name === draft.domain && suggestion.available) {
          displayed = true;
          displayedPrice = suggestion.price;
          displayedCurrency = suggestion.currency;
        }
      }
      if (!displayed || displayedPrice === null || displayedCurrency === null) throw new Error('Search again to confirm price and availability');
      const suggestions = await this.provider.searchDomains(scope, draft.domain);
      let available = false;
      for (let suggestion of suggestions) if (suggestion.name === draft.domain && suggestion.available && suggestion.price === displayedPrice && suggestion.currency === displayedCurrency) available = true;
      if (!available) throw new Error('Domain availability or price changed');
      await this.provider.registerDomain(scope, draft);
      this.saveDomainDraft(scope, null);
      if (sameScope(this.selectedScope, scope)) {
        this.domainDraft = null;
        await this.openDomains();
      }
    } catch (error) {
      if (sameScope(this.selectedScope, scope)) { this.actionError = errorText(error as Error); this.publish(); }
    } finally {
      this.mutationLocks.delete(lock);
      if (sameScope(this.selectedScope, scope)) { this.domainBusy = false; this.publish(); }
    }
  }

  requestPrimaryDomain(domain: string): void {
    const rows = this.domainsLoad.data;
    if (rows === null) return;
    for (let row of rows) if (row.name === domain && !row.primary) { this.primaryCandidate = domain; this.publish(); return; }
  }

  cancelPrimaryDomain(): void { this.primaryCandidate = null; this.publish(); }

  async confirmPrimaryDomain(): Promise<void> {
    const scope = this.selectedScope;
    const domain = this.primaryCandidate;
    const site = this.siteForScope();
    if (scope === null || domain === null || site === null || !site.capability.domains || this.domainBusy) return;
    const lock = scope.accountId + ':' + scope.siteId + ':primary:' + domain;
    if (this.mutationLocks.has(lock)) return;
    this.mutationLocks.add(lock);
    this.domainBusy = true;
    this.actionError = null;
    this.publish();
    try {
      await this.provider.setPrimaryDomain(scope, domain);
      if (sameScope(this.selectedScope, scope)) {
        this.primaryCandidate = null;
        const account = this.account(this.provider.loadSnapshot());
        if (account !== null) this.sitesLoad = { phase: 'ready', data: account.sites, stale: false, error: null };
        await this.openDomains();
      }
    } catch (error) {
      if (sameScope(this.selectedScope, scope)) { this.actionError = errorText(error as Error); this.publish(); }
    } finally {
      this.mutationLocks.delete(lock);
      if (sameScope(this.selectedScope, scope)) { this.domainBusy = false; this.publish(); }
    }
  }

  state(): MigrationViewState {
    return {
      sites: this.sitesLoad, selected: this.selectedScope === null ? null : cloneScope(this.selectedScope), siteQuery: this.siteQuery,
      pinnedLocalIds: this.pinnedLocalIds.slice(), pages: this.pagesLoad, pageStatus: this.pageStatus, pageQuery: this.pageQuery,
      pageNextCursor: this.pageNextCursor, pageBusy: this.pageBusy, support: this.supportLoad, supportDraft: this.supportDraft,
      supportSending: this.supportSending, faq: this.faqLoad, diagnostics: this.diagnostics.slice(), stats: this.statsLoad,
      statsWindow: this.statsWindow, statsCard: this.statsCard, statsPreference: this.statsPreference, domains: this.domainsLoad,
      domainQuery: this.domainQuery, domainResults: this.domainResultsLoad, domainDraft: this.domainDraft, domainBusy: this.domainBusy,
      primaryCandidate: this.primaryCandidate, actionError: this.actionError
    };
  }
}

