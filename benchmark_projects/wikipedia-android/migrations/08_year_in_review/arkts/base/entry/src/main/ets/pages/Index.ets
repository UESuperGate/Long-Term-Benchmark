import { common } from '@kit.AbilityKit';
import { CallbackFeaturePageOwner, FeatureEffect, FeatureInput, FeatureLeaf, FeaturePageOwner } from '../integration/FeaturePageIntegration';
import { FeatureStore } from '../model/FeatureStore';

class LocalLeaf implements FeatureLeaf { emit(_effect: FeatureEffect): void {} }
function record(value: string): Record<string, Object> { return JSON.parse(value) as Record<string, Object>; }

function newEvent(name: string): Record<string, Object> {
  const obj = record('{}');
  obj['name'] = name;
  return obj;
}

@Entry
@Component
struct Index {
  @State liveStep: string = 'Ready';
  @State surface: string = 'year_in_review';
  @State sessionId: string = '';
  @State featureAvailableText: string = 'false';
  @State availableText: string = '-';
  @State entryVisibleText: string = '-';
  @State suppressionReason: string = 'none';
  @State errorText: string = '';
  @State retryVisible: boolean = false;
  @State flowText: string = '-';
  @State yearText: string = '-';
  @State pageIndex: number = 0;
  @State pageCount: number = 0;
  @State progressText: string = '-';
  @State loadingFlag: boolean = false;
  @State shareSheetVisible: boolean = false;
  @State sharedSlideId: string = '-';
  @State cacheInvalidated: boolean = false;
  @State cacheText: string = '{}';
  @State status: string = 'ready';

  @State shareSlideIdText: string = '';

  private store: FeatureStore = new FeatureStore();
  private runtimeOwnerId: string = 'YearReviewIndex:' + String(Date.now());
  private runtimeOwner?: FeaturePageOwner;

  async aboutToAppear(): Promise<void> {
    const context = getContext(this) as common.UIAbilityContext;
    const input: FeatureInput = {
      sessionId: 'normal-launch',
      state: record('{"surface":"year_in_review"}'),
      persistence: record('{}'),
      external: record('{}'),
      leaf: new LocalLeaf()
    };
    await this.createRuntimeOwner().mount(context, input);
  }

  createRuntimeOwner(): FeaturePageOwner {
    if (this.runtimeOwner !== undefined) {
      return this.runtimeOwner;
    }
    const store = this.store;
    const ownerId = this.runtimeOwnerId;
    this.runtimeOwner = new CallbackFeaturePageOwner(
      async (context, input) => {
        this.shareSlideIdText = '';
        await store.mount(context, input);
        this.syncFromStore('mounted given');
      },
      async (event) => {
        await store.dispatch(event);
        this.syncFromStore('dispatch: ' + String(event['name'] ?? ''));
      },
      () => store.currentState(),
      () => store.currentPersistence(),
      () => store.featureAvailable(),
      () => ownerId
    );
    return this.runtimeOwner;
  }

  private syncFromStore(stepLabel: string): void {
    this.liveStep = stepLabel;
    const state = this.store.currentState();
    const persistence = this.store.currentPersistence();

    this.surface = typeof state['surface'] === 'string' ? (state['surface'] as string) : 'year_in_review';
    this.sessionId = typeof state['sessionId'] === 'string' ? (state['sessionId'] as string) : '';
    this.featureAvailableText = String(this.store.featureAvailable());

    this.availableText = typeof state['available'] === 'boolean' ? String(state['available'] as boolean) : '-';
    this.entryVisibleText = typeof state['entryVisible'] === 'boolean' ? String(state['entryVisible'] as boolean) : '-';
    this.suppressionReason = typeof state['suppressionReason'] === 'string' && (state['suppressionReason'] as string).length > 0
      ? (state['suppressionReason'] as string) : 'none';

    this.errorText = typeof state['error'] === 'string' ? (state['error'] as string) : '';
    this.retryVisible = state['retryVisible'] === true;

    this.flowText = typeof state['flow'] === 'string' && (state['flow'] as string).length > 0
      ? (state['flow'] as string) : '-';
    this.yearText = typeof state['year'] === 'number' ? String(state['year'] as number) : '-';
    this.pageIndex = typeof state['pageIndex'] === 'number' ? (state['pageIndex'] as number) : 0;
    this.pageCount = typeof state['pageCount'] === 'number' ? (state['pageCount'] as number) : 0;
    this.progressText = typeof state['progress'] === 'number' ? (state['progress'] as number).toFixed(2) : '-';
    this.loadingFlag = state['loading'] === true;

    this.shareSheetVisible = state['shareSheetVisible'] === true;
    this.sharedSlideId = typeof state['sharedSlideId'] === 'string' && (state['sharedSlideId'] as string).length > 0
      ? (state['sharedSlideId'] as string) : '-';

    this.cacheInvalidated = state['cacheInvalidated'] === true;
    const rawCache = persistence['cache'];
    this.cacheText = rawCache !== undefined && rawCache !== null ? JSON.stringify(rawCache) : '{}';

    const summary = record('{}');
    summary['state'] = state;
    summary['persistence'] = persistence;
    this.status = JSON.stringify(summary, null, 2);
  }

  private async dispatchUi(event: Record<string, Object>, label: string): Promise<void> {
    await this.createRuntimeOwner().dispatch(event);
    this.liveStep = label;
  }

  private async commitShareSlide(): Promise<void> {
    const entered = this.shareSlideIdText.trim();
    const fallback = this.sharedSlideId !== '-' && this.sharedSlideId.length > 0
      ? this.sharedSlideId
      : 'slide_' + String(this.pageIndex);
    const ev = newEvent('shareCurrentSlide');
    ev['slideId'] = entered.length > 0 ? entered : fallback;
    await this.dispatchUi(ev, 'ui: shareCurrentSlide');
  }

  build() {
    Column({ space: 10 }) {
      Text('Wikipedia — Year in Review 2026 (base)')
        .fontSize(20)
        .fontWeight(FontWeight.Bold)
        .width('100%')
      Text('Step: ' + this.liveStep)
        .fontSize(12)
        .fontColor('#2563EB')
        .width('100%')
      Text(`Surface: ${this.surface} | Session: ${this.sessionId} | Available: ${this.featureAvailableText}`)
        .fontSize(12)
        .fontColor('#374151')
        .width('100%')

      Scroll() {
        Column({ space: 10 }) {
          if (this.surface === 'activity') {
            Column({ space: 6 }) {
              Text('Campaign Availability Gate')
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .width('100%')
              Text(`Available: ${this.availableText} | Entry visible: ${this.entryVisibleText} | Suppression: ${this.suppressionReason}`)
                .fontSize(13)
                .width('100%')
            }
            .width('100%')
          } else if (this.surface === 'settings') {
            Column({ space: 8 }) {
              Text('Reading History & Cache')
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .width('100%')
              Text(`Invalidated: ${this.cacheInvalidated} | Cache: ${this.cacheText}`)
                .fontSize(12)
                .width('100%')
              Button('Clear reading history')
                .id('clear_reading_history_btn')
                .width('100%')
                .height(38)
                .onClick(() => {
                  void this.dispatchUi(newEvent('clearReadingHistory'), 'ui: clearReadingHistory');
                })
            }
            .width('100%')
          } else {
            Column({ space: 8 }) {
              if (this.retryVisible || this.errorText.length > 0) {
                Column({ space: 6 }) {
                  if (this.errorText.length > 0) {
                    Text('Error: ' + this.errorText)
                      .fontSize(13)
                      .fontColor('#B91C1C')
                      .width('100%')
                  }
                  if (this.retryVisible) {
                    Button('Retry Year in Review')
                      .id('retry_yir_btn')
                      .width('100%')
                      .height(38)
                      .onClick(() => {
                        void this.dispatchUi(newEvent('retryYearInReview'), 'ui: retryYearInReview');
                      })
                  }
                }
                .width('100%')
              }

              if (!this.retryVisible) {
                Button('Load Year in Review')
                  .id('load_yir_btn')
                  .width('100%')
                  .height(38)
                  .onClick(() => {
                    void this.dispatchUi(newEvent('loadYearInReview'), 'ui: loadYearInReview');
                  })

                Text(`Flow: ${this.flowText} | Year: ${this.yearText} | Page: ${this.pageIndex + 1}/${this.pageCount > 0 ? String(this.pageCount) : '-'} | Progress: ${this.progressText} | Loading: ${this.loadingFlag}`)
                  .fontSize(13)
                  .width('100%')

                Button('Next slide')
                  .id('advance_page_btn')
                  .width('100%')
                  .height(38)
                  .onClick(() => {
                    void this.dispatchUi(newEvent('advancePage'), 'ui: advancePage');
                  })

                Row({ space: 6 }) {
                  TextInput({ text: this.shareSlideIdText, placeholder: 'Slide ID' })
                    .id('share_slide_id_input')
                    .layoutWeight(1)
                    .height(38)
                    .onChange((value: string) => {
                      this.shareSlideIdText = value;
                    })
                    .onSubmit(() => {
                      void this.commitShareSlide();
                    })
                  Button('Share slide')
                    .id('share_slide_btn')
                    .height(38)
                    .onClick(() => {
                      void this.commitShareSlide();
                    })
                }
                .width('100%')

                Text(`Share sheet: ${this.shareSheetVisible} | Shared slide: ${this.sharedSlideId}`)
                  .fontSize(12)
                  .fontColor('#047857')
                  .width('100%')
              }
            }
            .width('100%')
          }

          Text(this.status)
            .fontSize(11)
            .width('100%')
            .padding(12)
            .backgroundColor('#EEF2F7')
        }
        .width('100%')
      }
      .align(Alignment.TopStart)
      .layoutWeight(1)
      .width('100%')
    }
    .width('100%')
    .height('100%')
    .padding(16)
    .backgroundColor('#FAFAFC')
  }
}
