import common from '@ohos.app.ability.common';
import fs from '@ohos.file.fs';
import util from '@ohos.util';
import { DomainSearch, DomainSearchClock, DomainSearchResult } from '../core/DomainSearch';
import { HttpReply } from '../core/WordPress';

interface ScheduledCall { id: number; at: number; callback: () => void; }
class ControlledClock implements DomainSearchClock {
  now: number = 0;
  private sequence: number = 0;
  private pending: ScheduledCall[] = [];
  setTimeout(callback: () => void, delayMs: number): number {
    const id = ++this.sequence;
    this.pending.push({ id, at: this.now + delayMs, callback });
    return id;
  }
  clearTimeout(id: number): void { this.pending = this.pending.filter((entry: ScheduledCall) => entry.id !== id); }
  async advance(target: number): Promise<void> {
    while (true) {
      this.pending.sort((a: ScheduledCall, b: ScheduledCall) => a.at - b.at);
      if (!this.pending.length || this.pending[0].at > target) break;
      const next = this.pending.shift()!;
      this.now = next.at;
      next.callback();
      for (let i = 0; i < 16; i++) await Promise.resolve();
    }
    this.now = target;
    for (let i = 0; i < 16; i++) await Promise.resolve();
  }
}
interface QueryInput { atMs: number; query: string; completion: CompletionInput; }
interface CompletionInput { atMs: number; domains: string[]; }
interface GivenInput { querySequence: QueryInput[]; }
interface EventInput { toMs: number; }
interface ExpectedState { visibleDomains?: string[]; }
interface ExpectedEffect { name: string; query?: string; dispatchAtMs?: number; count?: number; }
interface ExpectedInput { state: ExpectedState; effects: ExpectedEffect[]; }
interface TimingCase { caseId: string; given: GivenInput; event: EventInput; expected: ExpectedInput; }
interface ContractInput { cases: TimingCase[]; }
interface DispatchObservation { query: string; atMs: number; }
interface StateObservation { atMs: number; state: string; domains: string[]; }
interface SuggestionRow { product_id: number; domain_name: string; cost: string; is_free: boolean; relevance: number; supports_privacy: boolean; }
interface CaseObservation { caseId: string; passed: boolean; dispatches: DispatchObservation[]; states: StateObservation[]; }
interface ProbeReport { passed: boolean; agentResult: boolean; formalFourWayPassed: boolean; evidenceLevel: string; cases: CaseObservation[]; error: string; }

@Entry
@Component
struct Index {
  @State private status: string = 'Running native product timing';
  @State private output: string = '';
  aboutToAppear(): void { this.run(); }
  private async run(): Promise<void> {
    const report: ProbeReport = { passed: false, agentResult: false, formalFourWayPassed: false,
      evidenceLevel: 'native-product-core-with-injected-test-clock', cases: [], error: '' };
    const context = getContext(this) as common.UIAbilityContext;
    try {
      const bytes = await context.resourceManager.getRawFileContent('domain-contract.json');
      const contract = JSON.parse(new util.TextDecoder().decodeToString(bytes)) as ContractInput;
      for (const input of contract.cases) {
        if (!['dm_state_005_debounced_latest_search', 'dm_state_012_blank_query_suppressed',
          'dm_state_013_pre_debounce_not_dispatched'].includes(input.caseId)) continue;
        const clock = new ControlledClock();
        const dispatches: DispatchObservation[] = [];
        const states: StateObservation[] = [];
        const search = new DomainSearch(async (route: string): Promise<HttpReply> => {
          if (route.startsWith('/products')) return { status: 200, body: '{}' };
          const query = decodeURIComponent((/query=([^&]*)/.exec(route) || ['', ''])[1]);
          dispatches.push({ query, atMs: clock.now });
          const source = input.given.querySequence.find((entry: QueryInput) => entry.query.trim() === query);
          if (!source) throw new Error('Unexpected production search query: ' + query);
          return new Promise<HttpReply>((resolve) => {
            clock.setTimeout(() => {
              const suggestions: SuggestionRow[] = source.completion.domains.map((domain: string): SuggestionRow => ({
                product_id: 42, domain_name: domain, cost: '$12', is_free: false, relevance: 1, supports_privacy: true
              }));
              resolve({ status: 200, body: JSON.stringify(suggestions) });
            }, Math.max(0, source.completion.atMs - clock.now));
          });
        }, (state: DomainSearchResult): void => {
          states.push({ atMs: clock.now, state: state.state, domains: state.proposals.map((row) => row.domain) });
        }, clock);
        for (const query of input.given.querySequence) {
          await clock.advance(query.atMs);
          search.setQuery(query.query);
        }
        await clock.advance(input.event.toMs);
        const effects = input.expected.effects.filter((effect: ExpectedEffect) => effect.name === 'searchForDomains');
        const wanted: DispatchObservation[] = [];
        for (const effect of effects) {
          for (let i = 0; i < (effect.count || 0); i++) wanted.push({ query: effect.query || '', atMs: effect.dispatchAtMs || 0 });
        }
        if (JSON.stringify(dispatches) !== JSON.stringify(wanted)) throw new Error(input.caseId + ': dispatch mismatch');
        const domains = states.length ? states[states.length - 1].domains : [];
        if (JSON.stringify(domains) !== JSON.stringify(input.expected.state.visibleDomains || [])) {
          throw new Error(input.caseId + ': visible domain mismatch');
        }
        if (states.some((state: StateObservation) => state.domains.includes('old.example'))) throw new Error('Stale result published');
        report.cases.push({ caseId: input.caseId, passed: true, dispatches, states });
        search.cancel();
      }
      if (report.cases.length !== 3) throw new Error('Incomplete canonical timing fixture');
      report.passed = true;
      this.status = 'Native product timing passed';
    } catch (error) {
      report.error = (error as Error).message;
      this.status = 'Native product timing failed';
    }
    this.output = JSON.stringify(report);
    const file = fs.openSync(context.filesDir + '/domain-timing-report.json', fs.OpenMode.CREATE | fs.OpenMode.READ_WRITE | fs.OpenMode.TRUNC);
    try { fs.writeSync(file.fd, this.output); } finally { fs.closeSync(file); }
  }
  build() {
    Column({ space: 10 }) {
      Text(this.status).id('domain-timing-status')
      Text(this.output).id('domain-timing-report')
    }.width('100%').height('100%').padding(20)
  }
}
