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
  @State surface: string = 'settings';
  @State sessionId: string = '';
  @State errorText: string = '';
  @State retryVisible: boolean = false;
  @State amountPresets: number[] = [1, 3, 5];
  @State frequencyPresets: number[] = [5, 10, 20];
  @State selectedAmountText: string = '-';
  @State amountSource: string = '-';
  @State amountError: string = '';
  @State confirmEnabled: boolean = true;
  @State selectedFrequencyText: string = '-';
  @State reminderVisible: boolean = false;
  @State articleSummary: string = '';
  @State status: string = 'ready';

  @State customAmountText: string = '';
  @State saveTimestampText: string = '';
  @State epochDayText: string = '';

  private store: FeatureStore = new FeatureStore();
  private runtimeOwnerId: string = 'DonationIndex:' + String(Date.now());
  private runtimeOwner?: FeaturePageOwner;

  async aboutToAppear(): Promise<void> {
    const context = getContext(this) as common.UIAbilityContext;
    const input: FeatureInput = {
      sessionId: 'normal-launch',
      state: record('{"surface":"settings"}'),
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
        this.customAmountText = '';
        this.saveTimestampText = '';
        this.epochDayText = '';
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

    this.surface = typeof state['surface'] === 'string' ? (state['surface'] as string) : 'settings';
    this.sessionId = typeof state['sessionId'] === 'string' ? (state['sessionId'] as string) : '';
    this.errorText = typeof state['error'] === 'string' ? (state['error'] as string) : '';
    this.retryVisible = state['retryVisible'] === true;

    const rawAmounts = state['amountPresets'];
    if (Array.isArray(rawAmounts) && rawAmounts.length > 0) {
      const next: number[] = [];
      for (let i = 0; i < rawAmounts.length; i++) {
        next.push(Number(rawAmounts[i]));
      }
      this.amountPresets = next;
    } else {
      this.amountPresets = [1, 3, 5];
    }

    const rawFreqs = state['frequencyPresets'];
    if (Array.isArray(rawFreqs) && rawFreqs.length > 0) {
      const nextFreq: number[] = [];
      for (let i = 0; i < rawFreqs.length; i++) {
        nextFreq.push(Number(rawFreqs[i]));
      }
      this.frequencyPresets = nextFreq;
    } else {
      this.frequencyPresets = [5, 10, 20];
    }

    this.selectedAmountText = typeof state['selectedAmount'] === 'number'
      ? String(state['selectedAmount'] as number) : '-';
    this.amountSource = typeof state['amountSource'] === 'string' && (state['amountSource'] as string).length > 0
      ? (state['amountSource'] as string) : '-';
    this.amountError = typeof state['amountError'] === 'string' ? (state['amountError'] as string) : '';
    this.confirmEnabled = state['confirmEnabled'] !== false;
    this.selectedFrequencyText = typeof state['selectedFrequency'] === 'number'
      ? String(state['selectedFrequency'] as number) : '-';
    this.reminderVisible = state['reminderVisible'] === true;

    const visit = Number(persistence['articleVisit'] ?? 0);
    const freq = Number(persistence['articleFrequency'] ?? 0);
    const ready = persistence['isReminderReady'] === true;
    const shown = Number(persistence['timesReminderShown'] ?? 0);
    const goals = Number(persistence['goalReachedCount'] ?? 0);
    this.articleSummary = `Visits: ${visit}/${freq} | Ready: ${ready} | Shown: ${shown} | Goals: ${goals}`;

    const summary = record('{}');
    summary['state'] = state;
    summary['persistence'] = persistence;
    this.status = JSON.stringify(summary, null, 2);
  }

  private async dispatchUi(event: Record<string, Object>, label: string): Promise<void> {
    await this.createRuntimeOwner().dispatch(event);
    this.liveStep = label;
  }

  private async commitCustomAmount(): Promise<void> {
    const ev = newEvent('enterCustomAmount');
    ev['text'] = this.customAmountText;
    await this.dispatchUi(ev, 'ui: enterCustomAmount');
  }

  build() {
    Column({ space: 10 }) {
      Text('Wikipedia — Donation Reminder V3 (final)')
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
          if (this.retryVisible || this.errorText.length > 0) {
            Column({ space: 6 }) {
              if (this.errorText.length > 0) {
                Text('Error: ' + this.errorText)
                  .fontSize(13)
                  .fontColor('#B91C1C')
                  .width('100%')
              }
              if (this.retryVisible) {
                Button('Retry configuration')
                  .id('retry_config_btn')
                  .width('100%')
                  .height(38)
                  .onClick(() => {
                    void this.dispatchUi(newEvent('retryConfiguration'), 'ui: retryConfiguration');
                  })
              }
            }
            .width('100%')
          }

          if (this.surface !== 'article' && this.surface !== 'donation_reminder') {
            Column({ space: 8 }) {
              Text('Donation Amount Presets')
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .width('100%')
              Row({ space: 8 }) {
                ForEach(this.amountPresets, (amt: number, idx: number) => {
                  Button('$' + String(amt))
                    .id('amount_preset_' + String(idx))
                    .layoutWeight(1)
                    .height(38)
                    .onClick(() => {
                      const ev = newEvent('selectDonationPreset');
                      ev['amount'] = amt;
                      ev['index'] = idx;
                      void this.dispatchUi(ev, 'ui: selectDonationPreset');
                    })
                }, (amt: number, idx: number) => String(idx) + ':' + String(amt))
              }
              .width('100%')

              Row({ space: 6 }) {
                TextInput({ text: this.customAmountText, placeholder: 'Custom amount' })
                  .id('custom_amount_input')
                  .layoutWeight(1)
                  .height(38)
                  .onChange((value: string) => {
                    this.customAmountText = value;
                  })
                  .onSubmit(() => {
                    void this.commitCustomAmount();
                  })
                Button('Clear')
                  .id('custom_amount_clear_btn')
                  .height(38)
                  .onClick(() => {
                    this.customAmountText = '';
                  })
                Button('Apply')
                  .id('custom_amount_apply_btn')
                  .height(38)
                  .onClick(() => {
                    void this.commitCustomAmount();
                  })
              }
              .width('100%')

              Text(`Amount: ${this.selectedAmountText} | Source: ${this.amountSource} | Error: ${this.amountError.length > 0 ? this.amountError : 'none'} | Confirm: ${this.confirmEnabled}`)
                .fontSize(12)
                .width('100%')

              Text('Reading Frequency (articles)')
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .width('100%')
              Row({ space: 8 }) {
                ForEach(this.frequencyPresets, (freq: number, idx: number) => {
                  Button(String(freq) + 'x')
                    .id('frequency_preset_' + String(idx))
                    .layoutWeight(1)
                    .height(38)
                    .onClick(() => {
                      const ev = newEvent('selectReadFrequency');
                      ev['frequency'] = freq;
                      ev['index'] = idx;
                      void this.dispatchUi(ev, 'ui: selectReadFrequency');
                    })
                }, (freq: number, idx: number) => String(idx) + ':' + String(freq))
              }
              .width('100%')

              Text(`Frequency: ${this.selectedFrequencyText}`)
                .fontSize(12)
                .width('100%')

              Row({ space: 6 }) {
                TextInput({ text: this.saveTimestampText, placeholder: 'Setup timestamp (ms)' })
                  .id('save_timestamp_input')
                  .layoutWeight(1)
                  .height(38)
                  .onChange((value: string) => {
                    this.saveTimestampText = value;
                  })
                Button('Save reminder')
                  .id('save_reminder_btn')
                  .height(38)
                  .enabled(this.confirmEnabled)
                  .onClick(() => {
                    const trimmed = this.saveTimestampText.trim();
                    const parsed = Number(trimmed);
                    const ts = trimmed.length > 0 && !Number.isNaN(parsed) ? parsed : Date.now();
                    const ev = newEvent('saveReminder');
                    ev['timestamp'] = ts;
                    void this.dispatchUi(ev, 'ui: saveReminder');
                  })
              }
              .width('100%')
            }
            .width('100%')
          } else {
            Column({ space: 8 }) {
              Text('Article Reading & Prompt')
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .width('100%')
              Text(this.articleSummary)
                .fontSize(12)
                .width('100%')
              Row({ space: 6 }) {
                TextInput({ text: this.epochDayText, placeholder: 'Current epoch day' })
                  .id('epoch_day_input')
                  .layoutWeight(1)
                  .height(38)
                  .onChange((value: string) => {
                    this.epochDayText = value;
                  })
                Button('Check reminder')
                  .id('consume_prompt_btn')
                  .height(38)
                  .onClick(() => {
                    const trimmed = this.epochDayText.trim();
                    const parsed = Number(trimmed);
                    const day = trimmed.length > 0 && !Number.isNaN(parsed) ? parsed : Math.floor(Date.now() / 86400000);
                    const ev = newEvent('consumeReminderPrompt');
                    ev['currentEpochDay'] = day;
                    void this.dispatchUi(ev, 'ui: consumeReminderPrompt');
                  })
              }
              .width('100%')
              Text(this.reminderVisible ? 'Donation reminder visible!' : 'Reminder visible: false')
                .fontSize(13)
                .fontColor('#047857')
                .width('100%')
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
