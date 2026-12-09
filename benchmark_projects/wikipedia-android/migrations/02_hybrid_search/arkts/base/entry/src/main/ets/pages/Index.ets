import {
  CallbackHybridPageOwner,
  HybridIntegrationInput,
  HybridIntegrationState,
  HybridPageOwner
} from '../integration/HybridPageIntegration';

@Entry
@Component
struct Index {
  @State query: string = '';
  @State phase: string = 'idle';
  @State liveStep: string = 'Ready';
  private runtimeOwnerId: string = 'Index:' + String(Date.now());

  async aboutToAppear(): Promise<void> {
  }

  private updateQuery(value: string): void {
    this.query = value;
  }

  private submitSearch(): void {
    this.liveStep = 'ui: submitSearch';
    this.phase = this.query.length > 0 ? 'standard_success' : 'idle';
  }

  createRuntimeOwner(): HybridPageOwner {
    return new CallbackHybridPageOwner(
      async (_context, input: HybridIntegrationInput): Promise<void> => {
        this.updateQuery(input.settings.query);
        this.liveStep = 'mounted given';
      },
      (): void => {
        this.liveStep = 'ui: openHybridSearch';
      },
      async (): Promise<void> => {
        this.submitSearch();
      },
      async (): Promise<void> => {
        this.submitSearch();
      },
      async (): Promise<void> => {
        this.liveStep = 'ui: rateSemanticResult';
      },
      async (): Promise<void> => {
        this.liveStep = 'ui: turnOffHybridSearch';
      },
      (query: string): void => {
        this.updateQuery(query);
      },
      (): HybridIntegrationState => ({
        phase: this.phase, lexicalTitles: [], semanticTitles: [], retryAvailable: false
      }),
      (): string => 'standard',
      (): string => this.query,
      (): string[] => [],
      (): boolean => false,
      (): string => this.runtimeOwnerId
    );
  }

  build() {
    Column({ space: 12 }) {
      Text('Wikipedia Search')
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
            this.submitSearch();
          })
        Button('Search')
          .id('search_submit_btn')
          .height(36)
          .onClick(() => {
            this.submitSearch();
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
            this.liveStep = 'ui: openHybridSearch';
          })
        Button('Opt out')
          .id('hybrid_opt_out_btn')
          .fontSize(12)
          .height(36)
          .layoutWeight(1)
          .onClick(() => {
            this.liveStep = 'ui: turnOffHybridSearch';
          })
        Button('Retry')
          .id('hybrid_retry_btn')
          .fontSize(12)
          .height(36)
          .layoutWeight(1)
          .onClick(() => {
            this.submitSearch();
          })
      }
      .width('100%')
      Scroll() {
        Column({ space: 10 }) {
          Text('Mode: standard / ' + this.phase)
            .width('100%')
          Text('Standard search (pre-feature)')
            .fontWeight(FontWeight.Bold)
            .width('100%')
          Row({ space: 8 }) {
            Text('Pre-feature item 0').layoutWeight(1)
            Button('Useful')
              .id('semantic_rate_0_true')
              .fontSize(12)
              .height(34)
              .onClick(() => {
                this.liveStep = 'ui: rateSemanticResult(0,true)';
              })
            Button('Not useful')
              .id('semantic_rate_0_false')
              .fontSize(12)
              .height(34)
              .onClick(() => {
                this.liveStep = 'ui: rateSemanticResult(0,false)';
              })
          }
          .width('100%')
          Row({ space: 8 }) {
            Text('Pre-feature item 1').layoutWeight(1)
            Button('Useful')
              .id('semantic_rate_1_true')
              .fontSize(12)
              .height(34)
              .onClick(() => {
                this.liveStep = 'ui: rateSemanticResult(1,true)';
              })
            Button('Not useful')
              .id('semantic_rate_1_false')
              .fontSize(12)
              .height(34)
              .onClick(() => {
                this.liveStep = 'ui: rateSemanticResult(1,false)';
              })
          }
          .width('100%')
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
