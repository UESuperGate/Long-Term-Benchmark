import { common } from '@kit.AbilityKit';
import {
  FeedbackLeaf,
  FeedbackPayload,
  HybridSearchSettings,
  HybridSearchState,
  SearchHttpLeaf,
  StandardSearchLeaf
} from '../model/HybridSearchModels';
import { HttpSearchLeaf, SearchJsonTransport } from '../model/HttpSearchLeaf';
import { HybridSearchPageStore } from '../model/HybridSearchPageStore';
import {
  CallbackHybridPageOwner,
  HybridIntegrationFeedbackLeaf,
  HybridIntegrationInput,
  HybridIntegrationStandardSearchLeaf,
  HybridIntegrationState,
  HybridPageOwner
} from '../integration/HybridPageIntegration';

class PageFeedbackLeaf implements FeedbackLeaf {
  private onSubmit: (message: string) => void;

  constructor(onSubmit: (message: string) => void) {
    this.onSubmit = onSubmit;
  }

  async submit(payload: FeedbackPayload): Promise<void> {
    this.onSubmit(payload.elementId + ':' + String(payload.position));
  }
}

class PageStandardSearchLeaf implements StandardSearchLeaf {
  private onRequest: (query: string) => void;

  constructor(onRequest: (query: string) => void) {
    this.onRequest = onRequest;
  }

  request(query: string): void {
    this.onRequest(query);
  }
}

@Entry
@Component
struct Index {
  @State query: string = 'Paris';
  @State mode: string = 'standard';
  @State phase: string = 'idle';
  @State sections: string[] = [];
  @State lexical: string[] = [];
  @State semantic: string[] = [];
  @State retryAvailable: boolean = false;
  @State notice: string = '';
  @State feedback: string = '';
  @State liveStep: string = 'Ready';
  private page?: HybridSearchPageStore;
  private runtimeOwnerId: string = 'Index:' + String(Date.now());

  async aboutToAppear(): Promise<void> {
    const context = getContext(this) as common.UIAbilityContext;
    await this.initialize(context, {
      language: 'fr',
      experimentGroup: 'lexicalsemantic',
      remoteEnabled: true,
      hybridEnabled: true,
      query: this.query
    }, new HttpSearchLeaf(), new PageFeedbackLeaf((message: string) => {
      this.feedback = message;
    }), new PageStandardSearchLeaf((query: string) => {
      this.query = query;
    }));
  }

  private async initialize(context: common.UIAbilityContext, settings: HybridSearchSettings,
    httpLeaf: SearchHttpLeaf, feedbackLeaf: FeedbackLeaf,
    standardSearchLeaf: StandardSearchLeaf): Promise<void> {
    this.query = settings.query;
    this.page = await HybridSearchPageStore.create(
      context,
      settings,
      httpLeaf,
      feedbackLeaf,
      standardSearchLeaf
    );
    this.sync(this.page.viewModel.state);
  }

  private openHybrid(): void {
    if (this.page) {
      this.liveStep = 'ui: openHybridSearch';
      this.page.openHybrid();
      this.sync(this.page.viewModel.state);
    }
  }

  private async submitSearch(): Promise<void> {
    if (this.page) {
      this.liveStep = 'ui: submitSearch';
      this.sync(await this.page.submit());
    }
  }

  private async retrySearch(): Promise<void> {
    if (this.page) {
      this.liveStep = 'ui: retryAndComplete';
      this.sync(await this.page.retry());
    }
  }

  private async rateResult(title: string, position: number, positive: boolean): Promise<void> {
    if (this.page) {
      this.liveStep = 'ui: rateSemanticResult';
      await this.page.rate(title, position, positive);
    }
  }

  private async optOut(): Promise<void> {
    if (this.page) {
      this.liveStep = 'ui: turnOffHybridSearch';
      await this.page.optOut();
      this.sync(this.page.viewModel.state);
    }
  }

  private updateQuery(value: string): void {
    this.query = value;
    this.page?.updateQuery(value);
  }

  private sync(state: HybridSearchState): void {
    this.mode = this.page?.mode ?? 'standard';
    this.phase = state.phase;
    this.sections = this.page ? this.page.sections().slice() : [];
    this.lexical = state.lexicalTitles.slice();
    this.semantic = state.semanticTitles.slice();
    this.retryAvailable = state.retryAvailable;
    this.notice = state.notice ?? '';
  }

  createRuntimeOwner(): HybridPageOwner {
    return new CallbackHybridPageOwner(
      async (context: common.UIAbilityContext, input: HybridIntegrationInput): Promise<void> => {
        await this.initialize(
          context,
          input.settings as HybridSearchSettings,
          new HttpSearchLeaf(input.transport as SearchJsonTransport),
          input.feedback as HybridIntegrationFeedbackLeaf as FeedbackLeaf,
          input.standardSearch as HybridIntegrationStandardSearchLeaf as StandardSearchLeaf
        );
        this.liveStep = 'mounted given';
      },
      (): void => { this.openHybrid(); },
      async (): Promise<void> => { await this.submitSearch(); },
      async (): Promise<void> => { await this.retrySearch(); },
      async (title: string, position: number, positive: boolean): Promise<void> => {
        await this.rateResult(title, position, positive);
      },
      async (): Promise<void> => { await this.optOut(); },
      (query: string): void => { this.updateQuery(query); },
      (): HybridIntegrationState => this.page ? this.page.viewModel.state : {
        phase: this.phase, lexicalTitles: this.lexical, semanticTitles: this.semantic,
        retryAvailable: this.retryAvailable, notice: this.notice
      },
      (): string => this.page ? this.page.mode : this.mode,
      (): string => this.query,
      (): string[] => this.page ? this.page.sections() : [],
      (): boolean => this.page !== undefined,
      (): string => this.runtimeOwnerId
    );
  }

  build() {
    Column({ space: 12 }) {
      Text('Wikipedia Hybrid Search')
        .fontSize(24)
        .fontWeight(FontWeight.Bold)
        .width('100%')
      Text('Step: ' + this.liveStep)
        .fontSize(12)
        .fontColor('#2563EB')
        .width('100%')
      Row({ space: 8 }) {
        TextInput({ text: this.query, placeholder: 'Search Wikipedia' })
          .id('search_query_input')
          .layoutWeight(1)
          .onChange((value: string) => {
            this.updateQuery(value);
          })
          .onSubmit(() => {
            void this.submitSearch();
          })
        Button('Search')
          .id('search_submit_btn')
          .height(36)
          .onClick(async () => {
            await this.submitSearch();
          })
      }
      .width('100%')
      Row({ space: 8 }) {
        Button('Open hybrid')
          .id('hybrid_open_btn')
          .fontSize(12)
          .height(36)
          .layoutWeight(1)
          .onClick(() => {
            this.openHybrid();
          })
        Button('Opt out')
          .id('hybrid_opt_out_btn')
          .fontSize(12)
          .height(36)
          .layoutWeight(1)
          .onClick(async () => {
            await this.optOut();
          })
        if (this.phase === 'error' || this.retryAvailable) {
          Button('Retry')
            .id('hybrid_retry_btn')
            .fontSize(12)
            .height(36)
            .layoutWeight(1)
            .onClick(async () => {
              await this.retrySearch();
            })
        }
      }
      .width('100%')
      Scroll() {
        Column({ space: 10 }) {
          Text('Mode: ' + this.mode + ' / ' + this.phase)
            .width('100%')
          if (this.notice.length > 0) {
            Text(this.notice)
              .fontColor('#B32424')
              .width('100%')
          }
          ForEach(this.sections, (section: string) => {
            if (section === 'lexical') {
              Column({ space: 4 }) {
                Text('Lexical results').fontWeight(FontWeight.Bold).width('100%')
                ForEach(this.lexical, (title: string) => {
                  Text(title).width('100%')
                }, (title: string, index: number) => String(index) + ':' + title)
              }
              .width('100%')
            } else {
              Column({ space: 6 }) {
                Text('Semantic results').fontWeight(FontWeight.Bold).width('100%')
                ForEach(this.semantic, (title: string, index: number) => {
                  Row({ space: 8 }) {
                    Text(title).layoutWeight(1)
                    Button('Useful')
                      .id('semantic_rate_' + String(index) + '_true')
                      .fontSize(12)
                      .height(34)
                      .onClick(() => {
                        void this.rateResult(title, index, true);
                      })
                    Button('Not useful')
                      .id('semantic_rate_' + String(index) + '_false')
                      .fontSize(12)
                      .height(34)
                      .onClick(() => {
                        void this.rateResult(title, index, false);
                      })
                  }
                  .width('100%')
                }, (title: string, index: number) => String(index) + ':' + title)
              }
              .width('100%')
            }
          }, (section: string) => section)
          if (this.feedback.length > 0) {
            Text(this.feedback)
              .fontSize(12)
              .width('100%')
          }
        }
        .width('100%')
      }
      .align(Alignment.TopStart)
      .layoutWeight(1)
      .width('100%')
    }
    .width('100%')
    .height('100%')
    .padding(20)
  }
}
