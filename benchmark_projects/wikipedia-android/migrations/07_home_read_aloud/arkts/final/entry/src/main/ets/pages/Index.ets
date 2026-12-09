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
  @State surface: string = 'home';
  @State sessionId: string = '';
  @State language: string = '-';
  @State experimentGroup: string = '-';
  @State moduleEnabled: boolean = false;
  @State topicId: string = '-';
  @State pageIdText: string = '-';
  @State audioResolved: boolean = false;
  @State captionsLoaded: boolean = false;
  @State cueCount: number = 0;
  @State isPlaying: boolean = false;
  @State isBuffering: boolean = false;
  @State playWhenReady: boolean = false;
  @State isInFocus: boolean = true;
  @State hasFinishedPlayback: boolean = false;
  @State positionMillis: number = 0;
  @State durationMillis: number = 0;
  @State displayPositionMillis: number = 0;
  @State resolveAttempt: number = 0;
  @State hasError: boolean = false;
  @State retryVisible: boolean = false;
  @State status: string = 'ready';

  @State topicIdText: string = '';
  @State scrubFractionText: string = '';

  private store: FeatureStore = new FeatureStore();
  private runtimeOwnerId: string = 'ReadAloudIndex:' + String(Date.now());
  private runtimeOwner?: FeaturePageOwner;

  async aboutToAppear(): Promise<void> {
    const context = getContext(this) as common.UIAbilityContext;
    const input: FeatureInput = {
      sessionId: 'normal-launch',
      state: record('{"surface":"home"}'),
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
        this.topicIdText = '';
        this.scrubFractionText = '';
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

    this.surface = typeof state['surface'] === 'string' ? (state['surface'] as string) : 'home';
    this.sessionId = typeof state['sessionId'] === 'string' ? (state['sessionId'] as string) : '';
    this.language = typeof state['language'] === 'string' ? (state['language'] as string) : '-';
    this.experimentGroup = typeof state['experimentGroup'] === 'string' ? (state['experimentGroup'] as string) : '-';
    this.moduleEnabled = state['moduleEnabled'] === true;

    this.topicId = typeof state['topicId'] === 'string' && (state['topicId'] as string).length > 0
      ? (state['topicId'] as string) : '-';
    this.pageIdText = typeof state['pageId'] === 'number' ? String(state['pageId'] as number) : '-';
    this.audioResolved = state['audioResolved'] === true;
    this.captionsLoaded = state['captionsLoaded'] === true;
    this.cueCount = Number(state['cueCount'] ?? 0);
    this.isPlaying = state['isPlaying'] === true;
    this.isBuffering = state['isBuffering'] === true;
    this.playWhenReady = state['playWhenReady'] === true;
    this.isInFocus = state['isInFocus'] !== false;
    this.hasFinishedPlayback = state['hasFinishedPlayback'] === true;
    this.positionMillis = Number(state['positionMillis'] ?? 0);
    this.durationMillis = Number(state['durationMillis'] ?? 0);
    this.displayPositionMillis = state['displayPositionMillis'] !== undefined
      ? Number(state['displayPositionMillis'])
      : this.positionMillis;
    this.resolveAttempt = Number(state['resolveAttempt'] ?? 0);
    this.hasError = state['hasError'] === true;
    this.retryVisible = state['retryVisible'] === true;

    const summary = record('{}');
    summary['state'] = state;
    summary['persistence'] = persistence;
    this.status = JSON.stringify(summary, null, 2);
  }

  private async dispatchUi(event: Record<string, Object>, label: string): Promise<void> {
    await this.createRuntimeOwner().dispatch(event);
    this.liveStep = label;
  }

  private async commitOpenReadAloud(): Promise<void> {
    const ev = newEvent('openReadAloudModule');
    ev['topicId'] = this.topicIdText.trim();
    await this.dispatchUi(ev, 'ui: openReadAloudModule');
  }

  private async commitScrubFraction(): Promise<void> {
    const trimmed = this.scrubFractionText.trim();
    const parsed = Number(trimmed);
    const fraction = trimmed.length > 0 && !Number.isNaN(parsed) ? parsed : 0;
    const ev = newEvent('scrubToFraction');
    ev['fraction'] = fraction;
    await this.dispatchUi(ev, 'ui: scrubToFraction');
  }

  build() {
    Column({ space: 10 }) {
      Text('Wikipedia — Home Read Aloud (final)')
        .fontSize(20)
        .fontWeight(FontWeight.Bold)
        .width('100%')
      Text('Step: ' + this.liveStep)
        .fontSize(12)
        .fontColor('#2563EB')
        .width('100%')
      Text(`Surface: ${this.surface} | Session: ${this.sessionId}`)
        .fontSize(12)
        .fontColor('#374151')
        .width('100%')

      Scroll() {
        Column({ space: 10 }) {
          if (this.surface !== 'read_aloud_card') {
            Column({ space: 8 }) {
              Text('Home Feed — Read Aloud Module')
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .width('100%')
              Text(`Language: ${this.language} | Group: ${this.experimentGroup} | Module enabled: ${this.moduleEnabled}`)
                .fontSize(12)
                .width('100%')
              Row({ space: 6 }) {
                TextInput({ text: this.topicIdText, placeholder: 'Topic ID' })
                  .id('topic_id_input')
                  .layoutWeight(1)
                  .height(38)
                  .onChange((value: string) => {
                    this.topicIdText = value;
                  })
                  .onSubmit(() => {
                    void this.commitOpenReadAloud();
                  })
                Button('Open Read Aloud')
                  .id('open_read_aloud_btn')
                  .height(38)
                  .onClick(() => {
                    void this.commitOpenReadAloud();
                  })
              }
              .width('100%')
            }
            .width('100%')
          } else {
            Column({ space: 8 }) {
              Text('Read Aloud Card')
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .width('100%')
              Text(`Topic: ${this.topicId} | Page: ${this.pageIdText} | Audio: ${this.audioResolved} | Captions: ${this.captionsLoaded} (${this.cueCount})`)
                .fontSize(12)
                .width('100%')
              Text(`Playing: ${this.isPlaying} | Buffering: ${this.isBuffering} | Queued: ${this.playWhenReady} | Focus: ${this.isInFocus} | Finished: ${this.hasFinishedPlayback}`)
                .fontSize(12)
                .width('100%')
              Text(`Position: ${this.positionMillis} / ${this.durationMillis} ms (Display: ${this.displayPositionMillis} ms) | Attempt: ${this.resolveAttempt}`)
                .fontSize(12)
                .width('100%')

              Row({ space: 8 }) {
                Button('Play')
                  .id('play_btn')
                  .layoutWeight(1)
                  .height(38)
                  .enabled(!this.isPlaying)
                  .onClick(() => {
                    void this.dispatchUi(newEvent('pressPlay'), 'ui: pressPlay');
                  })
                Button('Pause')
                  .id('pause_btn')
                  .layoutWeight(1)
                  .height(38)
                  .enabled(this.isPlaying)
                  .onClick(() => {
                    void this.dispatchUi(newEvent('pressPause'), 'ui: pressPause');
                  })
                Button('Lose Focus')
                  .id('lose_focus_btn')
                  .layoutWeight(1)
                  .height(38)
                  .onClick(() => {
                    void this.dispatchUi(newEvent('loseCardFocus'), 'ui: loseCardFocus');
                  })
              }
              .width('100%')

              Row({ space: 6 }) {
                TextInput({ text: this.scrubFractionText, placeholder: 'Fraction (0.0 - 1.0)' })
                  .id('scrub_fraction_input')
                  .layoutWeight(1)
                  .height(38)
                  .onChange((value: string) => {
                    this.scrubFractionText = value;
                  })
                  .onSubmit(() => {
                    void this.commitScrubFraction();
                  })
                Button('Seek')
                  .id('scrub_apply_btn')
                  .height(38)
                  .onClick(() => {
                    void this.commitScrubFraction();
                  })
              }
              .width('100%')

              if (this.hasError || this.retryVisible) {
                Column({ space: 6 }) {
                  if (this.hasError) {
                    Text(`Playback error (attempt ${this.resolveAttempt})`)
                      .fontSize(13)
                      .fontColor('#B91C1C')
                      .width('100%')
                  }
                  Button('Retry Playback')
                    .id('retry_playback_btn')
                    .width('100%')
                    .height(38)
                    .onClick(() => {
                      const state = this.store.currentState();
                      const ev = newEvent('retryPlayback');
                      if (typeof state['audioUrl'] === 'string' && (state['audioUrl'] as string).length > 0) {
                        ev['audioUrl'] = state['audioUrl'] as string;
                      }
                      void this.dispatchUi(ev, 'ui: retryPlayback');
                    })
                }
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
