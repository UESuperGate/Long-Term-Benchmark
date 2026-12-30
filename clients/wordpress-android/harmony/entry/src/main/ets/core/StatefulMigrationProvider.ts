import {
  AccountSnapshot, Capability, ConversationRecord, DiagnosticRecord, DomainDraft, DomainRecord,
  DomainSuggestion, FaqCategory, FaqContent, FaqEntry, MigrationProvider, MigrationSnapshot,
  MigrationTransport, PageAction, PageRecord, PageSlice, PageStatus, Scope, SiteData, SiteRecord,
  SnapshotStorage, StatsItem, StatsPreference, StatsRecord, SupportDraft
} from './MigrationContract';

interface FailureRule {
  operation: string;
  reason: string;
}

interface RequestVersion {
  key: string;
  version: number;
}

interface PageMutationPayload {
  id: number;
  action: PageAction;
}

interface PageQueryPayload {
  status: PageStatus;
  query: string;
  cursor: string | null;
}

interface TicketPayload {
  body: string;
  logs: boolean;
  diagnostics: DiagnosticRecord[];
}

interface StatsPayload {
  window: string;
  card: string;
}

interface SearchPayload {
  query: string;
}

interface PrimaryPayload {
  domain: string;
}

function cloneSnapshot(snapshot: MigrationSnapshot): MigrationSnapshot {
  return JSON.parse(JSON.stringify(snapshot)) as MigrationSnapshot;
}

function validSnapshot(snapshot: MigrationSnapshot): boolean {
  if (snapshot.version !== 1 || !Array.isArray(snapshot.accounts)) return false;
  for (let i: number = 0; i < snapshot.accounts.length; i++) {
    let account: AccountSnapshot = snapshot.accounts[i];
    if (account === null || !Array.isArray(account.sites) || !Array.isArray(account.siteData) ||
      !Array.isArray(account.pinnedLocalIds) || !Array.isArray(account.recentLocalIds) || !Array.isArray(account.diagnostics)) return false;
    for (let j: number = 0; j < account.sites.length; j++) {
      let site: SiteRecord = account.sites[j];
      if (site === null || site.accountId !== account.accountId || site.capability === null) return false;
    }
    for (let j: number = 0; j < account.siteData.length; j++) {
      let data: SiteData = account.siteData[j];
      if (data === null || !Array.isArray(data.pages) || !Array.isArray(data.conversations) ||
        !Array.isArray(data.statsByWindow) || !Array.isArray(data.domains) || data.statsPreference === null) return false;
      if (data.domainDraft !== null && (data.domainDraft.accountId !== account.accountId || data.domainDraft.siteId !== data.siteId)) return false;
      if (data.supportDraft !== null && (data.supportDraft.accountId !== account.accountId || data.supportDraft.siteId !== data.siteId)) return false;
    }
  }
  return true;
}

function siteKey(scope: Scope): string {
  return scope.accountId + ':' + String(scope.siteId) + ':' + String(scope.localId);
}

function matchesScope(site: SiteRecord, scope: Scope): boolean {
  return site.accountId === scope.accountId && site.siteId === scope.siteId && site.localId === scope.localId;
}

function defaultPreference(): StatsPreference {
  return { window: 'day', visibleCards: ['views', 'visitors', 'sources', 'posts'] };
}

function emptySiteData(siteId: number): SiteData {
  return {
    siteId: siteId, pages: [], conversations: [], statsByWindow: [], domains: [],
    statsPreference: defaultPreference(), domainDraft: null, supportDraft: null
  };
}

function capability(full: boolean): Capability {
  return {
    pagesWrite: full, supportTickets: full, stats: full, domains: full, domainRegister: full
  };
}

function seedPage(id: number, title: string, status: PageStatus, content: string, isHomepage: boolean): PageRecord {
  return {
    id: id, title: title, status: status, content: content, parentId: null,
    isHomepage: isHomepage, restoreStatus: null
  };
}

const DAY_MS: number = 86400000;

// The controlled provider simulates one history per site. Every interval
// aggregates the same hourly observations, including comparisons and ranges.
function hourlyViews(day: number, hour: number, siteId: number): number {
  const sample = Math.abs(Math.sin(Math.floor(day / DAY_MS) * 17 + hour * 31 + siteId * 13));
  return Math.floor(sample * (hour < 7 ? 4 : 13));
}

function calendarStats(window: string, data: SiteData, card: string): StatsRecord {
  const separator = window.indexOf(':');
  const period = separator < 0 ? window : window.slice(0, separator);
  const today = new Date().toISOString().slice(0, 10);
  const anchor = separator < 0 ? today : window.slice(separator + 1);
  const parts = anchor.split('..');
  let key = parts[0];
  if (period === 'month') key = key.slice(0, 7) + '-01';
  if (period === 'year') key = key.slice(0, 4) + '-01-01';
  const date = new Date(key + 'T00:00:00Z');
  if (!Number.isFinite(date.getTime()) || date.toISOString().slice(0, 10) !== key) throw new Error('Invalid date');
  if (period === 'week') date.setUTCDate(date.getUTCDate() - (date.getUTCDay() + 6) % 7);
  const start = date.getTime();
  const year = date.getUTCFullYear();
  const month = date.getUTCMonth();
  let end = start + DAY_MS;
  if (period === 'week') end = start + 7 * DAY_MS;
  if (period === 'month') end = Date.UTC(year, month + 1, 1);
  if (period === 'year') end = Date.UTC(year + 1, 0, 1);
  if (period === 'custom') end = Date.parse(parts[1] + 'T00:00:00Z') + DAY_MS;
  if (!Number.isFinite(end) || end <= start || end - start > 366 * DAY_MS) throw new Error('Choose a range of 1–366 days');
  let previous = start - (end - start);
  if (period === 'month') previous = Date.UTC(year, month - 1, 1);
  if (period === 'year') previous = Date.UTC(year - 1, 0, 1);
  const points: StatsItem[] = [];
  const cutoff = Date.parse(today + 'T00:00:00Z') + DAY_MS;
  let views = 0;
  let previousViews = 0;
  for (let day = previous; day < Math.min(end, cutoff); day += DAY_MS) {
    const label = new Date(day).toISOString().slice(0, period === 'year' ? 7 : 10);
    let daily = 0;
    for (let hour = 0; hour < 24; hour++) {
      const value = hourlyViews(day, hour, data.siteId);
      daily += value;
      if (day >= start && period === 'day') points.push({ label: label + ' ' + String(hour) + ':00', views: value });
    }
    if (day < start) {
      previousViews += daily;
      continue;
    }
    views += daily;
    if (period !== 'day') {
      const last = points.length - 1;
      if (last >= 0 && points[last].label === label) points[last].views += daily;
      else points.push({ label: label, views: daily });
    }
  }
  const search = Math.floor(views * 0.51);
  const direct = Math.floor(views * 0.32);
  const sources: StatsItem[] = [{ label: 'Search', views: search }, { label: 'Direct', views: direct },
    { label: 'Social', views: views - search - direct }];
  const posts: StatsItem[] = [];
  for (let page of data.pages) {
    if (page.status === 'published' && posts.length < 5) {
      posts.push({ label: page.title, views: Math.floor(views / Math.pow(2, posts.length + 1)) });
    }
  }
  return { window: window, card: card, views: views, visitors: Math.floor(views * 0.64), previousViews: previousViews,
    points: points, sources: sources, posts: posts };
}

function seedLocal(): MigrationSnapshot {
  let first: SiteRecord = {
    accountId: 'local', siteId: 101, localId: 1, name: 'Field Notes', host: 'field-notes.local',
    accessible: true, capability: capability(true)
  };
  let second: SiteRecord = {
    accountId: 'local', siteId: 202, localId: 2, name: 'Studio Journal', host: 'studio-journal.local',
    accessible: true, capability: capability(true)
  };
  let limitedCapability: Capability = { pagesWrite: false, supportTickets: false, stats: false, domains: false, domainRegister: false };
  let third: SiteRecord = {
    accountId: 'local', siteId: 303, localId: 3, name: 'Community Archive', host: 'community-archive.local',
    accessible: true, capability: limitedCapability
  };
  let firstData: SiteData = emptySiteData(101);
  firstData.pages = [
    seedPage(1, 'Welcome', 'published', 'An introduction to the field journal.', true),
    seedPage(2, 'About the team', 'published', 'People behind the project.', false),
    seedPage(3, 'Contact', 'published', 'Ways to reach the team.', false),
    seedPage(4, 'Visit us', 'published', 'Hours and location.', false),
    seedPage(5, 'Research library', 'published', 'Reading and reference.', false),
    seedPage(6, 'Community', 'published', 'Community programs.', false),
    seedPage(7, 'Newsletter', 'published', 'Regular updates.', false),
    seedPage(8, 'Events', 'published', 'Upcoming gatherings.', false),
    seedPage(9, 'Accessibility', 'published', 'Accessibility information.', false),
    seedPage(10, 'Partners', 'published', 'Partner organizations.', false),
    seedPage(11, 'Volunteer', 'published', 'Volunteer opportunities.', false),
    seedPage(12, 'Resources', 'published', 'Useful links.', false),
    seedPage(13, 'Submission guide', 'published', 'How to submit material.', false),
    seedPage(14, 'Privacy', 'published', 'Privacy information.', false),
    seedPage(15, 'Membership', 'draft', 'Draft membership details.', false),
    seedPage(16, 'Winter program', 'scheduled', 'A future program.', false),
    seedPage(17, 'Old directions', 'trashed', 'Outdated directions.', false)
  ];
  firstData.conversations = [{
    id: 1, type: 'engineer', status: 'open', canAcceptReply: true,
    messages: [{ author: 'engineer', text: 'Welcome to support for Field Notes.' }]
  }];
  firstData.domains = [
    { name: 'field-notes.local', status: 'active', expiryDate: null, dnsStatus: 'connected', registrant: 'Field Notes', primary: true },
    { name: 'field-notes.org', status: 'active', expiryDate: '2028-06-30', dnsStatus: 'connected', registrant: 'Field Notes', primary: false }
  ];
  let secondData: SiteData = emptySiteData(202);
  secondData.pages = [
    seedPage(21, 'Studio home', 'published', 'Studio introduction.', true),
    seedPage(22, 'Portfolio', 'published', 'Selected projects.', false),
    seedPage(23, 'Services', 'draft', 'Service overview.', false),
    seedPage(24, 'Open house', 'scheduled', 'An upcoming open house.', false),
    seedPage(25, 'Legacy work', 'trashed', 'Past project information.', false)
  ];
  secondData.domains = [{ name: 'studio-journal.local', status: 'active', expiryDate: null, dnsStatus: 'connected', registrant: 'Studio Journal', primary: true }];
  let thirdData: SiteData = emptySiteData(303);
  thirdData.pages = [seedPage(31, 'Archive index', 'published', 'Community archive index.', true)];
  let account: AccountSnapshot = {
    accountId: 'local', sites: [first, second, third], selectedLocalId: 1,
    pinnedLocalIds: [1], recentLocalIds: [1], siteData: [firstData, secondData, thirdData],
    diagnostics: [{ id: 'startup', message: 'Local workspace initialized.' }]
  };
  return { version: 1, accounts: [account] };
}

export class StatefulMigrationProvider implements MigrationProvider {
  private storage: SnapshotStorage;
  private remote: MigrationTransport | null;
  private snapshot: MigrationSnapshot;
  private durableRaw: string = '';
  private failures: FailureRule[] = [];
  private versions: RequestVersion[] = [];
  private serial: number = 0;

  constructor(storage: SnapshotStorage, remote: MigrationTransport | null = null) {
    this.storage = storage;
    this.remote = remote;
    this.snapshot = { version: 1, accounts: [] };
    this.loadSnapshot();
  }

  loadSnapshot(): MigrationSnapshot {
    let raw: string = this.storage.read();
    if (raw.length > 0) {
      try {
        let parsed: MigrationSnapshot = JSON.parse(raw) as MigrationSnapshot;
        if (validSnapshot(parsed)) {
          this.snapshot = parsed;
          this.versions = [];
          this.repairSelection();
          this.durableRaw = raw;
          return cloneSnapshot(this.snapshot);
        }
      } catch (e) {
        throw new Error('Invalid stored snapshot');
      }
      throw new Error('Unsupported stored snapshot');
    }
    this.snapshot = this.remote === null ? seedLocal() : { version: 1, accounts: [] };
    this.versions = [];
    this.persist();
    return cloneSnapshot(this.snapshot);
  }

  saveSnapshot(snapshot: MigrationSnapshot): void {
    if (!validSnapshot(snapshot)) {
      throw new Error('Unsupported snapshot schema');
    }
    this.snapshot = cloneSnapshot(snapshot);
    this.versions = [];
    this.repairSelection();
    this.persist();
  }

  failNext(operation: string, reason: string = 'Simulated request failure'): void {
    this.failures.push({ operation: operation, reason: reason });
  }

  private consumeFailure(operation: string): void {
    for (let i: number = 0; i < this.failures.length; i++) {
      if (this.failures[i].operation === operation) {
        let reason: string = this.failures[i].reason;
        this.failures.splice(i, 1);
        throw new Error(reason);
      }
    }
  }

  private persist(): void {
    let nextRaw: string = JSON.stringify(this.snapshot);
    try {
      this.storage.write(nextRaw);
      this.durableRaw = nextRaw;
    } catch (e) {
      if (this.durableRaw.length > 0) this.snapshot = JSON.parse(this.durableRaw) as MigrationSnapshot;
      throw new Error('Snapshot write failed');
    }
  }

  private account(accountId: string): AccountSnapshot {
    for (let i: number = 0; i < this.snapshot.accounts.length; i++) {
      if (this.snapshot.accounts[i].accountId === accountId) {
        return this.snapshot.accounts[i];
      }
    }
    throw new Error('Account unavailable');
  }

  private ensureAccount(accountId: string): AccountSnapshot {
    for (let i: number = 0; i < this.snapshot.accounts.length; i++) {
      if (this.snapshot.accounts[i].accountId === accountId) {
        return this.snapshot.accounts[i];
      }
    }
    let account: AccountSnapshot = {
      accountId: accountId, sites: [], selectedLocalId: null, pinnedLocalIds: [], recentLocalIds: [],
      siteData: [], diagnostics: [{ id: 'startup', message: 'Account workspace initialized.' }]
    };
    this.snapshot.accounts.push(account);
    return account;
  }

  private site(scope: Scope): SiteRecord {
    let account: AccountSnapshot = this.account(scope.accountId);
    for (let i: number = 0; i < account.sites.length; i++) {
      if (matchesScope(account.sites[i], scope) && account.sites[i].accessible) {
        return account.sites[i];
      }
    }
    throw new Error('Site unavailable');
  }

  private data(scope: Scope): SiteData {
    this.site(scope);
    let account: AccountSnapshot = this.account(scope.accountId);
    for (let i: number = 0; i < account.siteData.length; i++) {
      if (account.siteData[i].siteId === scope.siteId) {
        return account.siteData[i];
      }
    }
    let data: SiteData = emptySiteData(scope.siteId);
    account.siteData.push(data);
    this.persist();
    return data;
  }

  private repairSelection(): void {
    for (let i: number = 0; i < this.snapshot.accounts.length; i++) {
      let account: AccountSnapshot = this.snapshot.accounts[i];
      let valid: boolean = false;
      for (let j: number = 0; j < account.sites.length; j++) {
        if (account.sites[j].localId === account.selectedLocalId && account.sites[j].accessible) {
          valid = true;
        }
      }
      if (!valid) {
        account.selectedLocalId = null;
      }
    }
  }

  private version(key: string): number {
    this.serial++;
    for (let i: number = 0; i < this.versions.length; i++) {
      if (this.versions[i].key === key) {
        this.versions[i].version = this.serial;
        return this.versions[i].version;
      }
    }
    this.versions.push({ key: key, version: this.serial });
    return this.serial;
  }

  private current(key: string, version: number): boolean {
    for (let i: number = 0; i < this.versions.length; i++) {
      if (this.versions[i].key === key) {
        return this.versions[i].version === version;
      }
    }
    return false;
  }

  private invalidateScope(scope: Scope): void {
    let prefix: string = siteKey(scope) + ':';
    for (let i: number = 0; i < this.versions.length; i++) {
      if (this.versions[i].key.indexOf(prefix) === 0) this.versions[i].version++;
    }
  }

  private async call(operation: string, scope: Scope, payload: string): Promise<string> {
    this.consumeFailure(operation);
    if (this.remote === null) {
      throw new Error('Remote transport unavailable');
    }
    return this.remote.call(operation, scope, payload);
  }

  async checkSiteAddress(accountId: string, host: string, remote: boolean): Promise<boolean> {
    const address = host.trim().toLowerCase();
    if (this.account(accountId).sites.some((s: SiteRecord) => s.host.toLowerCase() === address)) return false;
    if (remote !== (this.remote !== null)) throw new Error('Configure both workspace services');
    if (this.remote === null) return true;
    const scope: Scope = { accountId: accountId, siteId: 0, localId: 0 };
    const raw = await this.remote.call('checkSiteAddress', scope, JSON.stringify({ host: address }));
    const result = JSON.parse(raw) as SiteAddressResult;
    if (!result || result.host !== address || typeof result.available !== 'boolean') throw new Error('Invalid address result');
    return result.available;
  }
  async registerLocalSite(accountId: string, name: string, host: string, design: string = '', purpose: string = '', remote: boolean = false): Promise<SiteRecord> {
    this.consumeFailure('registerLocalSite');
    if (remote !== (this.remote !== null)) throw new Error('Configure both workspace services');
    const cleanName = name.trim();
    const cleanHost = host.trim().toLowerCase();
    if (accountId.length === 0 || cleanName.length === 0 || cleanName.length > 120 ||
      cleanHost.length === 0 || cleanHost.length > 253 || cleanHost.indexOf(' ') >= 0 ||
      !/^[a-z0-9]([a-z0-9-]*[a-z0-9])?(\.[a-z0-9]([a-z0-9-]*[a-z0-9])?)+$/.test(cleanHost) ||
      cleanHost.split('.').some((label: string) => label.length > 63)) throw new Error('Enter a valid site name and host');
    const account = this.account(accountId);
    let nextSiteId = 1;
    let nextLocalId = 1;
    for (const site of account.sites) {
      if (site.host.toLowerCase() === cleanHost) throw new Error('This site is already in Site Picker');
      if (site.siteId >= nextSiteId) nextSiteId = site.siteId + 1;
      if (site.localId >= nextLocalId) nextLocalId = site.localId + 1;
    }
    let created: SiteRecord = { accountId: accountId, siteId: nextSiteId,
      localId: nextLocalId, name: cleanName, host: cleanHost, accessible: true, design: design, purpose: purpose,
      capability: capability(true) };
    if (this.remote !== null) {
      const scope: Scope = { accountId: accountId, siteId: 0, localId: 0 };
      const raw = await this.remote.call('provisionSite', scope, JSON.stringify({
        name: cleanName, host: cleanHost, design: design, purpose: purpose, mutationId: accountId + '/' + cleanHost
      }));
      created = JSON.parse(raw) as SiteRecord;
      if (!created || created.accountId !== accountId || created.host !== cleanHost || created.accessible !== true ||
        typeof created.name !== 'string' || !created.capability || !Number.isSafeInteger(created.localId) ||
        !Number.isSafeInteger(created.siteId) || created.localId <= 0 || created.siteId <= 0)
        throw new Error('Invalid provisioned site');
      created.design = design;
      created.purpose = purpose;
    }
    const target = this.account(accountId);
    if (target.sites.some((s: SiteRecord) => s.localId === created.localId || s.siteId === created.siteId ||
      s.host.toLowerCase() === cleanHost)) throw new Error('This site is already registered');
    this.version(accountId + ':sites');
    target.sites.push(created);
    target.siteData.push(emptySiteData(created.siteId));
    target.selectedLocalId = created.localId;
    this.persist();
    return JSON.parse(JSON.stringify(created)) as SiteRecord;
  }
  async listSites(accountId: string): Promise<SiteRecord[]> {
    this.consumeFailure('listSites');
    if (this.remote !== null) {
      let scope: Scope = { accountId: accountId, siteId: 0, localId: 0 };
      let key: string = accountId + ':sites';
      let version: number = this.version(key);
      let raw: string = await this.remote.call('listSites', scope, '{}');
      let sites: SiteRecord[] = JSON.parse(raw) as SiteRecord[];
      if (!Array.isArray(sites)) {
        throw new Error('Invalid site response');
      }
      for (let i: number = 0; i < sites.length; i++) {
        if (sites[i].accountId !== accountId) {
          throw new Error('Cross-account site response');
        }
      }
      if (this.current(key, version)) {
        let account: AccountSnapshot = this.ensureAccount(accountId);
        account.sites = sites;
        account.diagnostics.push({ id: 'site-list-refresh', message: 'Site list refreshed.' });
        this.repairSelection();
        this.persist();
      }
      return sites;
    }
    return JSON.parse(JSON.stringify(this.account(accountId).sites)) as SiteRecord[];
  }

  readScope(scope: Scope): SiteData {
    return JSON.parse(JSON.stringify(this.data(scope))) as SiteData;
  }

  selectedScope(accountId: string): Scope | null {
    let account: AccountSnapshot = this.account(accountId);
    for (let i: number = 0; i < account.sites.length; i++) {
      let site: SiteRecord = account.sites[i];
      if (site.accessible && site.localId === account.selectedLocalId) {
        return { accountId: accountId, siteId: site.siteId, localId: site.localId };
      }
    }
    return null;
  }

  selectSite(accountId: string, localId: number): Scope {
    let account: AccountSnapshot = this.account(accountId);
    for (let i: number = 0; i < account.sites.length; i++) {
      let site: SiteRecord = account.sites[i];
      if (site.localId === localId && site.accessible) {
        if (account.selectedLocalId !== localId) {
          account.selectedLocalId = localId;
          let recent: number[] = [localId];
          for (let j: number = 0; j < account.recentLocalIds.length; j++) {
            if (account.recentLocalIds[j] !== localId) recent.push(account.recentLocalIds[j]);
          }
          account.recentLocalIds = recent;
          this.persist();
        }
        return { accountId: accountId, siteId: site.siteId, localId: site.localId };
      }
    }
    throw new Error('Site unavailable');
  }

  setPinned(accountId: string, localId: number, pinned: boolean): void {
    let account: AccountSnapshot = this.account(accountId);
    let valid: boolean = false;
    for (let i: number = 0; i < account.sites.length; i++) {
      if (account.sites[i].localId === localId && account.sites[i].accessible) valid = true;
    }
    if (!valid) throw new Error('Site unavailable');
    let nextPinned: number[] = [];
    let alreadyPinned: boolean = false;
    for (let j: number = 0; j < account.pinnedLocalIds.length; j++) {
      if (account.pinnedLocalIds[j] === localId) alreadyPinned = true;
      if (account.pinnedLocalIds[j] !== localId || pinned) nextPinned.push(account.pinnedLocalIds[j]);
    }
    if (pinned && !alreadyPinned) nextPinned.push(localId);
    account.pinnedLocalIds = nextPinned;
    this.persist();
  }

  setStatsPreference(scope: Scope, preference: StatsPreference): void {
    this.data(scope).statsPreference = JSON.parse(JSON.stringify(preference)) as StatsPreference;
    this.persist();
  }

  setSupportDraft(scope: Scope, draft: SupportDraft | null): void {
    if (draft !== null && (draft.accountId !== scope.accountId || draft.siteId !== scope.siteId)) throw new Error('Draft scope mismatch');
    this.data(scope).supportDraft = draft === null ? null : JSON.parse(JSON.stringify(draft)) as SupportDraft;
    this.persist();
  }

  setDomainDraft(scope: Scope, draft: DomainDraft | null): void {
    if (draft !== null && (draft.accountId !== scope.accountId || draft.siteId !== scope.siteId)) throw new Error('Draft scope mismatch');
    this.data(scope).domainDraft = draft === null ? null : JSON.parse(JSON.stringify(draft)) as DomainDraft;
    this.persist();
  }

  async listPages(scope: Scope, status: PageStatus, query: string, cursor: string | null): Promise<PageSlice> {
    this.site(scope);
    let trimmed: string = query.trim().toLowerCase();
    if (this.remote !== null) {
      let key: string = siteKey(scope) + ':pages';
      let version: number = this.version(key);
      let payload: PageQueryPayload = { status: status, query: query, cursor: cursor };
      let raw: string = await this.call('listPages', scope, JSON.stringify(payload));
      let result: PageSlice = JSON.parse(raw) as PageSlice;
      if (!Array.isArray(result.items)) throw new Error('Invalid page response');
      if (this.current(key, version)) {
        let data: SiteData = this.data(scope);
        for (let i: number = 0; i < result.items.length; i++) {
          let page: PageRecord = result.items[i];
          let found: boolean = false;
          for (let j: number = 0; j < data.pages.length; j++) {
            if (data.pages[j].id === page.id) {
              data.pages[j] = page;
              found = true;
            }
          }
          if (!found) data.pages.push(page);
        }
        this.persist();
      }
      return result;
    }
    this.consumeFailure('listPages');
    let all: PageRecord[] = [];
    let pages: PageRecord[] = this.data(scope).pages;
    for (let i: number = 0; i < pages.length; i++) {
      if (pages[i].status === status && pages[i].title.toLowerCase().indexOf(trimmed) >= 0) all.push(pages[i]);
    }
    let offset: number = cursor === null ? 0 : Number(cursor);
    if (!Number.isFinite(offset) || offset < 0) throw new Error('Invalid cursor');
    let items: PageRecord[] = all.slice(offset, offset + 10);
    let nextCursor: string | null = offset + 10 < all.length ? String(offset + 10) : null;
    return { items: JSON.parse(JSON.stringify(items)) as PageRecord[], nextCursor: nextCursor };
  }

  async mutatePage(scope: Scope, id: number, action: PageAction): Promise<PageRecord> {
    let site: SiteRecord = this.site(scope);
    if (!site.capability.pagesWrite) throw new Error('Page editing unavailable');
    let data: SiteData = this.data(scope);
    let original: PageRecord | null = null;
    for (let i: number = 0; i < data.pages.length; i++) if (data.pages[i].id === id) original = data.pages[i];
    if (original === null) throw new Error('Page unavailable');
    let result: PageRecord;
    if (this.remote !== null) {
      let payload: PageMutationPayload = { id: id, action: action };
      let raw: string = await this.call('mutatePage', scope, JSON.stringify(payload));
      result = JSON.parse(raw) as PageRecord;
      if (result === null || !Number.isInteger(result.id) || result.id < 1 || result.title.length === 0 ||
        (action !== 'duplicate' && result.id !== id) || (action === 'duplicate' && (result.id === id || result.status !== 'draft')) ||
        (action === 'publish' && result.status !== 'published') || (action === 'trash' && result.status !== 'trashed') ||
        (action === 'restore' && result.status === 'trashed')) throw new Error('Invalid page mutation response');
      data = this.data(scope);
      if (!this.site(scope).capability.pagesWrite) throw new Error('Page editing unavailable');
      let stillPresent: boolean = false;
      for (let i: number = 0; i < data.pages.length; i++) if (data.pages[i].id === id) stillPresent = true;
      if (!stillPresent) throw new Error('Page changed during request');
    } else {
      this.consumeFailure('mutatePage');
      result = JSON.parse(JSON.stringify(original)) as PageRecord;
      if (action === 'publish') {
        if (original.status !== 'draft' && original.status !== 'scheduled') throw new Error('Page cannot be published');
        result.status = 'published';
      } else if (action === 'trash') {
        if (original.status === 'trashed') throw new Error('Page already trashed');
        result.restoreStatus = original.status;
        result.status = 'trashed';
      } else if (action === 'restore') {
        if (original.status !== 'trashed') throw new Error('Page is not trashed');
        result.status = original.restoreStatus === null ? 'draft' : original.restoreStatus;
        result.restoreStatus = null;
      } else {
        let maxId: number = 0;
        for (let i: number = 0; i < data.pages.length; i++) if (data.pages[i].id > maxId) maxId = data.pages[i].id;
        result.id = maxId + 1;
        result.title = original.title + ' (copy)';
        result.status = 'draft';
        result.isHomepage = false;
        result.restoreStatus = null;
      }
    }
    this.invalidateScope(scope);
    if (action === 'duplicate') data.pages.push(result);
    else for (let i: number = 0; i < data.pages.length; i++) if (data.pages[i].id === id) data.pages[i] = result;
    this.persist();
    return result;
  }

  async listConversations(scope: Scope): Promise<ConversationRecord[]> {
    this.data(scope);
    if (this.remote !== null) {
      let key: string = siteKey(scope) + ':conversations';
      let version: number = this.version(key);
      let raw: string = await this.call('listConversations', scope, '{}');
      let result: ConversationRecord[] = JSON.parse(raw) as ConversationRecord[];
      if (!Array.isArray(result)) throw new Error('Invalid conversation response');
      if (this.current(key, version)) {
        let data: SiteData = this.data(scope);
        data.conversations = result;
        this.persist();
      }
      return result;
    }
    this.consumeFailure('listConversations');
    return JSON.parse(JSON.stringify(this.data(scope).conversations)) as ConversationRecord[];
  }

  async createTicket(scope: Scope, body: string, logs: boolean): Promise<ConversationRecord> {
    let site: SiteRecord = this.site(scope);
    if (!site.capability.supportTickets) throw new Error('Support tickets unavailable');
    let clean: string = body.trim();
    if (clean.length === 0) throw new Error('Enter a message');
    let data: SiteData = this.data(scope);
    let result: ConversationRecord;
    if (this.remote !== null) {
      let diagnostics: DiagnosticRecord[] = logs ? this.readDiagnostics(scope.accountId) : [];
      let payload: TicketPayload = { body: clean, logs: logs, diagnostics: diagnostics };
      let raw: string = await this.call('createTicket', scope, JSON.stringify(payload));
      result = JSON.parse(raw) as ConversationRecord;
      if (result === null || !Number.isInteger(result.id) || result.id < 1 || result.status.length === 0 ||
        !Array.isArray(result.messages)) throw new Error('Invalid ticket confirmation');
      data = this.data(scope);
      if (!this.site(scope).capability.supportTickets) throw new Error('Support tickets unavailable');
    } else {
      this.consumeFailure('createTicket');
      let maxId: number = 0;
      for (let i: number = 0; i < data.conversations.length; i++) if (data.conversations[i].id > maxId) maxId = data.conversations[i].id;
      result = {
        id: maxId + 1, type: 'ticket', status: 'open', canAcceptReply: true,
        messages: logs ? [{ author: 'user', text: clean }, { author: 'diagnostics', text: JSON.stringify(this.readDiagnostics(scope.accountId)) }] : [{ author: 'user', text: clean }]
      };
    }
    this.invalidateScope(scope);
    data.conversations.push(result);
    data.supportDraft = null;
    this.persist();
    return result;
  }

  readDiagnostics(accountId: string): DiagnosticRecord[] {
    return JSON.parse(JSON.stringify(this.account(accountId).diagnostics)) as DiagnosticRecord[];
  }

  readFaq(categoryId: string): FaqContent {
    let categories: FaqCategory[] = [
      { id: 'getting-started', title: 'Getting started' },
      { id: 'site-management', title: 'Site management' },
      { id: 'support', title: 'Support' }
    ];
    let all: FaqEntry[] = [
      { id: 'switch-site', categoryId: 'getting-started', question: 'How do I switch sites?', answer: 'Open the site picker and select an accessible site.' },
      { id: 'page-status', categoryId: 'site-management', question: 'Where are draft pages?', answer: 'Open Pages and choose the Draft tab.' },
      { id: 'stats', categoryId: 'site-management', question: 'Can I change the statistics period?', answer: 'Choose a day, week, month, or year on the Statistics screen.' },
      { id: 'logs', categoryId: 'support', question: 'Are logs included in support requests?', answer: 'Logs are attached only when you explicitly select that option for a request.' }
    ];
    let entries: FaqEntry[] = [];
    for (let i: number = 0; i < all.length; i++) if (categoryId.length === 0 || all[i].categoryId === categoryId) entries.push(all[i]);
    return { categories: categories, entries: entries };
  }

  async fetchStats(scope: Scope, window: string, card: string): Promise<StatsRecord> {
    let site: SiteRecord = this.site(scope);
    if (!site.capability.stats) throw new Error('Statistics unavailable');
    let data: SiteData = this.data(scope);
    if (this.remote !== null) {
      let key: string = siteKey(scope) + ':stats:' + window + ':' + card;
      let version: number = this.version(key);
      let payload: StatsPayload = { window: window, card: card };
      let raw: string = await this.call('fetchStats', scope, JSON.stringify(payload));
      let result: StatsRecord = JSON.parse(raw) as StatsRecord;
      if (result === null || result.window !== window || result.card !== card ||
        !Array.isArray(result.points) || !Array.isArray(result.sources) || !Array.isArray(result.posts)) throw new Error('Invalid statistics response');
      if (this.current(key, version)) {
        if (!this.site(scope).capability.stats) throw new Error('Statistics unavailable');
        data = this.data(scope);
        let replaced: boolean = false;
        for (let i: number = 0; i < data.statsByWindow.length; i++) {
          if (data.statsByWindow[i].window === window && data.statsByWindow[i].card === card) {
            data.statsByWindow[i] = result;
            replaced = true;
          }
        }
        if (!replaced) data.statsByWindow.push(result);
        this.persist();
      }
      return result;
    }
    this.consumeFailure('fetchStats');
    for (let i: number = 0; i < data.statsByWindow.length; i++) {
      if (data.statsByWindow[i].window === window) {
        let source: StatsRecord = data.statsByWindow[i];
        return { window: window, card: card, views: source.views, visitors: source.visitors, previousViews: source.previousViews,
          points: source.points, sources: source.sources, posts: source.posts };
      }
    }
    let period: string = window.indexOf(':') < 0 ? window : window.substring(0, window.indexOf(':'));
    if (period !== 'day' && period !== 'week' && period !== 'month' && period !== 'year' && period !== 'custom') {
      return { window: window, card: card, views: null, visitors: null, previousViews: null, points: [], sources: [], posts: [] };
    }
    let generated: StatsRecord = calendarStats(window, data, card);
    if (data.statsByWindow.length >= 64) data.statsByWindow.shift();
    data.statsByWindow.push(generated);
    this.persist();
    return generated;
  }

  async listDomains(scope: Scope): Promise<DomainRecord[]> {
    let site: SiteRecord = this.site(scope);
    if (!site.capability.domains) throw new Error('Domains unavailable');
    let data: SiteData = this.data(scope);
    if (this.remote !== null) {
      let key: string = siteKey(scope) + ':domains';
      let version: number = this.version(key);
      let raw: string = await this.call('listDomains', scope, '{}');
      let result: DomainRecord[] = JSON.parse(raw) as DomainRecord[];
      if (!Array.isArray(result)) throw new Error('Invalid domains response');
      if (this.current(key, version)) {
        if (!this.site(scope).capability.domains) throw new Error('Domains unavailable');
        data = this.data(scope);
        data.domains = result;
        this.persist();
      }
      return result;
    }
    this.consumeFailure('listDomains');
    return JSON.parse(JSON.stringify(data.domains)) as DomainRecord[];
  }

  async searchDomains(scope: Scope, query: string): Promise<DomainSuggestion[]> {
    let site: SiteRecord = this.site(scope);
    if (!site.capability.domainRegister) throw new Error('Domain registration unavailable');
    let clean: string = query.trim().toLowerCase();
    if (clean.length === 0) return [];
    if (this.remote !== null) {
      let payload: SearchPayload = { query: clean };
      let raw: string = await this.call('searchDomains', scope, JSON.stringify(payload));
      let result: DomainSuggestion[] = JSON.parse(raw) as DomainSuggestion[];
      if (!Array.isArray(result)) throw new Error('Invalid domain search response');
      return result;
    }
    this.consumeFailure('searchDomains');
    let base: string = clean;
    let dot: number = base.indexOf('.');
    if (dot >= 0) base = base.substring(0, dot);
    let current: DomainRecord[] = this.data(scope).domains;
    let names: string[] = [base + '.com', base + '.org', base + '.net'];
    let suggestions: DomainSuggestion[] = [];
    for (let i: number = 0; i < names.length; i++) {
      let available: boolean = true;
      for (let j: number = 0; j < current.length; j++) if (current[j].name === names[i]) available = false;
      suggestions.push({ name: names[i], available: available, price: available ? '$12.00' : null, currency: available ? 'USD' : null });
    }
    return suggestions;
  }

  async registerDomain(scope: Scope, draft: DomainDraft): Promise<DomainRecord> {
    let site: SiteRecord = this.site(scope);
    if (!site.capability.domainRegister) throw new Error('Domain registration unavailable');
    if (draft.accountId !== scope.accountId || draft.siteId !== scope.siteId) throw new Error('Draft scope mismatch');
    if (draft.contactName.trim().length === 0 || !/^[^\s@]+@[^\s@]+\.[^\s@.]+$/.test(draft.email.trim()) || draft.address.trim().length === 0 || !draft.termsAccepted) {
      throw new Error('Complete the registration details');
    }
    let result: DomainRecord;
    if (this.remote !== null) {
      let raw: string = await this.call('registerDomain', scope, JSON.stringify(draft));
      result = JSON.parse(raw) as DomainRecord;
      if (result === null || result.name !== draft.domain || result.status !== 'active') throw new Error('Invalid registration confirmation');
    } else {
      this.consumeFailure('registerDomain');
      let suggestions: DomainSuggestion[] = await this.searchDomains(scope, draft.domain);
      let available: boolean = false;
      for (let i: number = 0; i < suggestions.length; i++) if (suggestions[i].name === draft.domain && suggestions[i].available) available = true;
      if (!available) throw new Error('Domain unavailable');
      result = { name: draft.domain, status: 'active', expiryDate: null, dnsStatus: 'pending', registrant: draft.contactName, primary: false };
    }
    let data: SiteData = this.data(scope);
    if (!this.site(scope).capability.domainRegister) throw new Error('Domain registration unavailable');
    this.invalidateScope(scope);
    data.domains.push(result);
    data.domainDraft = null;
    this.persist();
    return result;
  }

  async setPrimaryDomain(scope: Scope, domain: string): Promise<DomainRecord> {
    let site: SiteRecord = this.site(scope);
    if (!site.capability.domains) throw new Error('Domains unavailable');
    let data: SiteData = this.data(scope);
    let target: DomainRecord | null = null;
    for (let i: number = 0; i < data.domains.length; i++) if (data.domains[i].name === domain) target = data.domains[i];
    if (target === null) throw new Error('Domain unavailable');
    if (target.primary) return target;
    let result: DomainRecord;
    if (this.remote !== null) {
      let payload: PrimaryPayload = { domain: domain };
      let raw: string = await this.call('setPrimaryDomain', scope, JSON.stringify(payload));
      result = JSON.parse(raw) as DomainRecord;
      if (result === null || result.name !== domain || !result.primary) throw new Error('Invalid primary domain confirmation');
      data = this.data(scope);
      site = this.site(scope);
      if (!site.capability.domains) throw new Error('Domains unavailable');
      let stillPresent: boolean = false;
      for (let i: number = 0; i < data.domains.length; i++) if (data.domains[i].name === domain) stillPresent = true;
      if (!stillPresent) throw new Error('Domain changed during request');
    } else {
      this.consumeFailure('setPrimaryDomain');
      result = { name: target.name, status: target.status, expiryDate: target.expiryDate,
        dnsStatus: target.dnsStatus, registrant: target.registrant, primary: true };
    }
    this.invalidateScope(scope);
    for (let i: number = 0; i < data.domains.length; i++) data.domains[i].primary = data.domains[i].name === domain;
    site.host = domain;
    this.persist();
    return result;
  }
}


interface SiteAddressResult { host: string; available: boolean; }
