export interface Scope {
  accountId: string;
  siteId: number;
  localId: number;
}

export interface RequestKey {
  scope: Scope;
  generation: number;
}

export type LoadPhase = 'idle' | 'loading' | 'ready' | 'empty' | 'error' | 'unavailable';

export interface Load<T> {
  phase: LoadPhase;
  data: T | null;
  stale: boolean;
  error: string | null;
}

export interface Capability {
  pagesWrite: boolean;
  supportTickets: boolean;
  stats: boolean;
  domains: boolean;
  domainRegister: boolean;
}

export interface SiteRecord {
  design?: string;
  purpose?: string;
  accountId: string;
  siteId: number;
  localId: number;
  name: string;
  host: string;
  accessible: boolean;
  capability: Capability;
}

export type PageStatus = 'published' | 'draft' | 'scheduled' | 'trashed';
export type PageAction = 'publish' | 'trash' | 'restore' | 'duplicate';

export interface PageRecord {
  id: number;
  title: string;
  status: PageStatus;
  content: string;
  parentId: number | null;
  isHomepage: boolean;
  restoreStatus: PageStatus | null;
}

export interface PageSlice {
  items: PageRecord[];
  nextCursor: string | null;
}

export interface SupportMessage {
  author: string;
  text: string;
}

export interface ConversationRecord {
  id: number;
  type: string;
  status: string;
  canAcceptReply: boolean;
  messages: SupportMessage[];
}

export interface FaqCategory {
  id: string;
  title: string;
}

export interface FaqEntry {
  id: string;
  categoryId: string;
  question: string;
  answer: string;
}

export interface FaqContent {
  categories: FaqCategory[];
  entries: FaqEntry[];
}

export interface DiagnosticRecord {
  id: string;
  message: string;
}

export interface StatsItem {
  label: string;
  views: number;
}

export interface StatsRecord {
  window: string;
  card: string;
  views: number | null;
  visitors: number | null;
  previousViews: number | null;
  points: StatsItem[];
  sources: StatsItem[];
  posts: StatsItem[];
}

export interface StatsPreference {
  window: string;
  visibleCards: string[];
}

export interface DomainRecord {
  name: string;
  status: string;
  expiryDate: string | null;
  dnsStatus: string | null;
  registrant: string | null;
  primary: boolean;
}

export interface DomainSuggestion {
  name: string;
  available: boolean;
  price: string | null;
  currency: string | null;
}

export interface DomainDraft {
  accountId: string;
  siteId: number;
  query: string;
  domain: string;
  contactName: string;
  email: string;
  address: string;
  termsAccepted: boolean;
}

export interface SupportDraft {
  accountId: string;
  siteId: number;
  body: string;
  attachLogs: boolean;
}

export interface SiteData {
  siteId: number;
  pages: PageRecord[];
  conversations: ConversationRecord[];
  statsByWindow: StatsRecord[];
  domains: DomainRecord[];
  statsPreference: StatsPreference;
  domainDraft: DomainDraft | null;
  supportDraft: SupportDraft | null;
}

export interface AccountSnapshot {
  accountId: string;
  sites: SiteRecord[];
  selectedLocalId: number | null;
  pinnedLocalIds: number[];
  recentLocalIds: number[];
  siteData: SiteData[];
  diagnostics: DiagnosticRecord[];
}

export interface MigrationSnapshot {
  version: number;
  accounts: AccountSnapshot[];
}

export interface SnapshotStorage {
  read(): string;
  write(value: string): void;
}

export interface MigrationTransport {
  call(operation: string, scope: Scope, payload: string): Promise<string>;
}

export interface MigrationProvider {
  checkSiteAddress?(accountId: string, host: string, remote: boolean): Promise<boolean>;
  registerLocalSite?(accountId: string, name: string, host: string, design?: string, purpose?: string, remote?: boolean): Promise<SiteRecord>;
  listSites(accountId: string): Promise<SiteRecord[]>;
  readScope(scope: Scope): SiteData;
  listPages(scope: Scope, status: PageStatus, query: string, cursor: string | null): Promise<PageSlice>;
  mutatePage(scope: Scope, id: number, action: PageAction): Promise<PageRecord>;
  listConversations(scope: Scope): Promise<ConversationRecord[]>;
  createTicket(scope: Scope, body: string, logs: boolean): Promise<ConversationRecord>;
  readDiagnostics(accountId: string): DiagnosticRecord[];
  readFaq(categoryId: string): FaqContent;
  fetchStats(scope: Scope, window: string, card: string): Promise<StatsRecord>;
  listDomains(scope: Scope): Promise<DomainRecord[]>;
  searchDomains(scope: Scope, query: string): Promise<DomainSuggestion[]>;
  registerDomain(scope: Scope, draft: DomainDraft): Promise<DomainRecord>;
  setPrimaryDomain(scope: Scope, domain: string): Promise<DomainRecord>;
  loadSnapshot(): MigrationSnapshot;
  saveSnapshot(snapshot: MigrationSnapshot): void;
}
