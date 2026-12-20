import { StateStorage } from './WikiModel';

/** r/50574 hybrid search application body (concurrent lexical + semantic). */

export interface HybridSearchHttpLeaf {
  prefix(query: string, language: string): Promise<string[]>;
  fullText(query: string, language: string): Promise<string[]>;
  semantic(query: string, language: string): Promise<string[]>;
}

export interface HybridFeedbackPayload {
  elementId: string;
  query: string;
  position: number;
  title: string;
}

export interface HybridFeedbackLeaf {
  submit(payload: HybridFeedbackPayload): Promise<void>;
}

export interface HybridStandardSearchLeaf {
  request(query: string): void;
}

export interface HybridSearchState {
  phase: string;
  lexicalTitles: string[];
  semanticTitles: string[];
  notice?: string;
  retryAvailable: boolean;
}

export interface HybridSearchSettings {
  language: string;
  experimentGroup: string;
  remoteEnabled: boolean;
  hybridEnabled: boolean;
  supportedLanguages?: string[];
  query: string;
}

export interface HybridJsonTransport {
  getJson(url: string): Promise<Record<string, Object>>;
}

interface SettledSearch {
  ok: boolean;
  values: string[];
}

const SUPPORTED = new Set(['fr', 'el']);
const LEXICAL_CAPACITY = 3;

export function hybridLanguageSupported(language: string, languages?:string[]): boolean {
  return languages?languages.includes(language.toLowerCase()):SUPPORTED.has(language);
}

export function hybridEligible(settings: HybridSearchSettings): boolean {
  return settings.remoteEnabled &&
    settings.hybridEnabled &&
    hybridLanguageSupported(settings.language,settings.supportedLanguages) &&
    (settings.experimentGroup === 'lexicalsemantic' || settings.experimentGroup === 'semanticlexical');
}

export function semanticSearchUrl(query: string, language: string): string {
  return 'https://semantic-search.wmcloud.org/api/search?query=' +
    encodeURIComponent(query) + '&k=3&table=' + encodeURIComponent(language + 'wiki_sections') +
    '&include_text=true';
}

export function lexicalSearchUrl(query: string, language: string, mode: 'prefix' | 'text'): string {
  return 'https://' + language + '.wikipedia.org/w/api.php?action=query&format=json' +
    '&generator=search&gsrnamespace=0&gsrlimit=3&gsrwhat=' + mode +
    '&gsrsearch=' + encodeURIComponent(query);
}

export function mapSemanticResults(body: Record<string, Object>): string[] {
  const values = body['semantic_search_results'] as Array<Record<string, Object>> | undefined;
  return (values || []).map((item: Record<string, Object>) => {
    const title = String(item['page_title'] ?? '');
    const section = String(item['section_header'] ?? '');
    return section.length > 0 ? title + '#' + section.replace(/ /g, '_') : title;
  });
}

export function mapLexicalResults(body: Record<string, Object>): string[] {
  const queryBody = body['query'] as Record<string, Object> | undefined;
  if (!queryBody) return [];
  const pages = queryBody['pages'] as Record<string, Record<string, Object>> | Array<Record<string, Object>> | undefined;
  if (!pages) return [];
  const list = Array.isArray(pages) ? pages : Object.values(pages);
  return list
    .slice()
    .sort((left: Record<string, Object>, right: Record<string, Object>) =>
      Number(left['index'] ?? 0) - Number(right['index'] ?? 0))
    .map((page: Record<string, Object>) => String(page['title'] ?? '').replace(/ /g, '_'));
}

export class HttpHybridSearchLeaf implements HybridSearchHttpLeaf {
  constructor(private transport: HybridJsonTransport) {}

  async prefix(query: string, language: string): Promise<string[]> {
    return mapLexicalResults(await this.transport.getJson(lexicalSearchUrl(query, language, 'prefix')));
  }

  async fullText(query: string, language: string): Promise<string[]> {
    return mapLexicalResults(await this.transport.getJson(lexicalSearchUrl(query, language, 'text')));
  }

  async semantic(query: string, language: string): Promise<string[]> {
    return mapSemanticResults(await this.transport.getJson(semanticSearchUrl(query, language)));
  }
}

export class HybridSearchViewModel {
  state: HybridSearchState = {
    phase: 'idle',
    lexicalTitles: [],
    semanticTitles: [],
    retryAvailable: false
  };
  private query: string = '';
  private language: string = '';
  private http: HybridSearchHttpLeaf;

  constructor(http: HybridSearchHttpLeaf) {
    this.http = http;
  }

  async search(query: string, language: string): Promise<HybridSearchState> {
    this.query = query;
    this.language = language;
    this.state = {
      phase: 'loading',
      lexicalTitles: [],
      semanticTitles: [],
      retryAvailable: false
    };
    if (query.length === 0 || language.length === 0) {
      this.state.phase = 'success';
      return this.state;
    }

    const lexicalPromise = this.lexicalBody(query, language)
      .then((values: string[]) => ({ ok: true, values } as SettledSearch))
      .catch(() => ({ ok: false, values: [] } as SettledSearch));
    const semanticPromise = this.http.semantic(query, language)
      .then((values: string[]) => ({ ok: true, values } as SettledSearch))
      .catch(() => ({ ok: false, values: [] } as SettledSearch));
    const outcomes = await Promise.all([lexicalPromise, semanticPromise]);
    if (!outcomes[0].ok && !outcomes[1].ok) {
      this.state = {
        phase: 'error',
        lexicalTitles: [],
        semanticTitles: [],
        retryAvailable: true
      };
      return this.state;
    }
    this.state = {
      phase: 'success',
      lexicalTitles: outcomes[0].values,
      semanticTitles: outcomes[1].values,
      notice: outcomes[0].values.length === 0 ? 'lexical_empty' :
        outcomes[1].values.length === 0 ? 'semantic_empty' : undefined,
      retryAvailable: false
    };
    return this.state;
  }

  retry(): Promise<HybridSearchState> {
    return this.search(this.query, this.language);
  }

  private async lexicalBody(query: string, language: string): Promise<string[]> {
    const values = await this.http.prefix(query, language);
    if (values.length < LEXICAL_CAPACITY) {
      values.push(...await this.http.fullText(query, language));
    }
    return Array.from(new Set(values));
  }
}

export class HybridSearchPreferences {
  constructor(private storage: StateStorage) {}

  async loadEnabled(fallback: boolean): Promise<boolean> {
    try {
      const raw = await this.storage.read();
      if (!raw) return fallback;
      const state = JSON.parse(raw) as { hybridEnabled?: boolean };
      return state.hybridEnabled === undefined ? fallback : state.hybridEnabled === true;
    } catch (_) {
      return fallback;
    }
  }

  async saveEnabled(enabled: boolean): Promise<void> {
    await this.storage.write(JSON.stringify({ hybridEnabled: enabled === true }));
  }
}

export class HybridSearchController {
  readonly viewModel: HybridSearchViewModel;
  mode: string = 'standard';
  private prefs: HybridSearchPreferences;
  private settings: HybridSearchSettings;
  private feedback: HybridFeedbackLeaf;
  private standardSearch: HybridStandardSearchLeaf;

  constructor(
    prefs: HybridSearchPreferences,
    settings: HybridSearchSettings,
    http: HybridSearchHttpLeaf,
    feedback: HybridFeedbackLeaf,
    standardSearch: HybridStandardSearchLeaf
  ) {
    this.prefs = prefs;
    this.settings = settings;
    this.feedback = feedback;
    this.standardSearch = standardSearch;
    this.viewModel = new HybridSearchViewModel(http);
    this.mode = 'standard';
  }

  static async create(
    storage: StateStorage,
    settings: HybridSearchSettings,
    http: HybridSearchHttpLeaf,
    feedback: HybridFeedbackLeaf,
    standardSearch: HybridStandardSearchLeaf
  ): Promise<HybridSearchController> {
    const prefs = new HybridSearchPreferences(storage);
    settings.hybridEnabled = await prefs.loadEnabled(settings.hybridEnabled);
    return new HybridSearchController(prefs, settings, http, feedback, standardSearch);
  }

  closeHybrid():void {this.mode='standard';}
  openHybrid(): void {
    this.mode = hybridEligible(this.settings) ? 'hybrid' : 'standard';
  }

  featureAvailable(): boolean {
    return this.settings.remoteEnabled &&
      hybridLanguageSupported(this.settings.language,this.settings.supportedLanguages) &&
      (this.settings.experimentGroup === 'lexicalsemantic' || this.settings.experimentGroup === 'semanticlexical');
  }

  async submit(): Promise<HybridSearchState> {
    if (!hybridEligible(this.settings)) {
      this.mode = 'standard';
      return this.viewModel.state;
    }
    this.mode = 'hybrid';
    return this.viewModel.search(this.settings.query, this.settings.language);
  }

  retry(): Promise<HybridSearchState> {
    return this.viewModel.retry();
  }

  async rate(title: string, position: number, positive: boolean): Promise<void> {
    if (!this.viewModel.state.semanticTitles.includes(title)) return;
    await this.feedback.submit({
      elementId: positive ? 'thumb_up' : 'thumb_down',
      query: this.settings.query,
      position: position + 1,
      title
    });
  }

  async optOut(): Promise<void> {
    this.settings.hybridEnabled = false;
    await this.prefs.saveEnabled(false);
    this.mode = 'standard';
    this.standardSearch.request(this.settings.query);
  }

  async optIn(): Promise<void> {
    this.settings.hybridEnabled = true;
    await this.prefs.saveEnabled(true);
    this.mode='standard';
  }

  updateFeature(remoteEnabled:boolean,experimentGroup:string,languages:string[]):void {
    this.settings.remoteEnabled=remoteEnabled;this.settings.experimentGroup=experimentGroup;this.settings.supportedLanguages=languages.slice();
    if(!hybridEligible(this.settings))this.mode='standard';
  }
  updateQuery(query: string): void {
    this.settings.query = query;
  }

  updateLanguage(language: string): void {
    this.settings.language = language;
    if (!hybridEligible(this.settings)) this.mode = 'standard';
  }

  currentSettings(): HybridSearchSettings {
    return {
      language: this.settings.language,
      experimentGroup: this.settings.experimentGroup,
      remoteEnabled: this.settings.remoteEnabled,
      hybridEnabled: this.settings.hybridEnabled,
      query: this.settings.query,
      supportedLanguages:this.settings.supportedLanguages?.slice()
    };
  }

  sections(): string[] {
    const result: string[] = [];
    const semanticFirst = this.settings.experimentGroup === 'semanticlexical';
    if (semanticFirst && this.viewModel.state.semanticTitles.length > 0) result.push('semantic');
    if (this.viewModel.state.lexicalTitles.length > 0) result.push('lexical');
    if (!semanticFirst && this.viewModel.state.semanticTitles.length > 0) result.push('semantic');
    return result;
  }
}
