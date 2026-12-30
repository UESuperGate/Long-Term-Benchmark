import { VoiceHistory, voiceScope, VOICE_GATEWAY_ORIGIN } from '../platform/VoiceHistory';
import { VoiceMessage, VoiceOutbox, VoiceEnvelope } from '../core/VoiceOutbox';
import fs from '@ohos.file.fs';
import { common } from '@kit.AbilityKit';
import { signalVoiceRecorder } from '../platform/SignalVoiceRecorder';
import { AttachmentAudioPlayer, AttachmentPlayback } from '../platform/AttachmentAudioPlayer';
import { VoiceDraftStore, VoicePreview } from '../platform/VoiceDraftStore';

@Component
export struct VoicePanel {
  @Prop conversation: string = '';
  @Prop replayId: string = '';
  @State private retry: boolean = false;
  private history: VoiceHistory | null = null;
  private scope: string = '';
  onBack: () => void = () => {};
  @State private busy: boolean = false;
  @State private recording: boolean = false;
  @State private paused: boolean = false;
  @State private preview: boolean = false;
  @State private elapsed: number = 0;
  @State private peaks: number[] = [];
  @State private playhead: number = 0;
  @State private duration: number = 0;
  @State private playing: boolean = false;
  @State private message: string = '';
  private widthVp: number = 0;
  private active: boolean = false;
  private store: VoiceDraftStore | null = null;
  private draft: VoicePreview | null = null;
  private player: AttachmentAudioPlayer = new AttachmentAudioPlayer((value: AttachmentPlayback) => {
    if (!this.active) return;
    this.playhead = value.positionMs;
    this.duration = value.durationMs;
    this.playing = value.state === 'playing';
    if (value.error) this.message = value.error;
  });

  aboutToAppear(): void {
    this.active = true;
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;

    signalVoiceRecorder.meter = (values: number[], elapsed: number, paused: boolean) => {
      this.elapsed = elapsed;
      this.peaks = values;
      this.paused = paused;
    };
    signalVoiceRecorder.changed = (recording: boolean) => {
      if (this.recording && !recording && !this.busy) {
        this.message = 'Recording interrupted. Start a new recording when ready.';
        this.reset();
      }
      this.recording = recording;
    };
    signalVoiceRecorder.failed = (message: string) => { this.message = message; };
    this.run(async () => {
      this.scope = await voiceScope(this.conversation);
      this.store = new VoiceDraftStore(context.filesDir, this.scope);
      this.history = new VoiceHistory(context.filesDir, this.scope);
      await this.restore();
    });
  }

  aboutToDisappear(): void {
    this.active = false;
    signalVoiceRecorder.meter = () => {};
    signalVoiceRecorder.changed = () => {};
    signalVoiceRecorder.failed = () => {};
    signalVoiceRecorder.cancel().catch(() => {});
    this.player.close().catch(() => {});
  }

  private reset(): void {
    this.paused = false;
    this.elapsed = 0;
    this.peaks = [];
    this.preview = false;
    this.draft = null;
  }

  private async run(work: () => Promise<void>): Promise<void> {
    if (!this.active || this.busy) return;
    this.busy = true;
    this.message = '';
    try { await work(); }
    catch (error) {
      if (this.active) this.message = (error as Error).message || 'Unable to process voice note';
    } finally {
      if (this.active) this.busy = false;
    }
  }

  private async restore(): Promise<void> {
    const store = this.store;
    if (!store) return;
    const history = this.history;
    if (!history) return;
    const rows = history.read();
    let draft: VoicePreview | null = null;
    if (this.replayId) {
      const selected = rows.find((row: VoiceMessage) => row.envelope.clientId === this.replayId);
      if (!selected) throw new Error('Voice message missing');
      draft = await history.preview(selected.envelope);
      this.retry = selected.status !== 'sent';
    } else {
      draft = await store.read();
      if (draft) {
        const id = draft.namespace;
        const prior = rows.find((row: VoiceMessage) => row.envelope.clientId === id);
        if (prior?.status === 'sent') {
          await store.releaseDraft(draft);
          return;
        }
        this.retry = !!prior;
      }
    }
    if (!this.active || !draft) return;
    this.preview = true;
    this.draft = draft;
    this.elapsed = draft.elapsed;
    this.peaks = draft.peaks;
    const file = await store.open(draft);
    if (!this.active) {
      fs.closeSync(file);
      return;
    }
    await this.player.openFile(file);
  }

  private async send(): Promise<void> {
    const history = this.history;
    const draft = this.draft;
    const store = this.store;
    if (!history || !draft || !store) return;
    await this.player.close();
    const prior = history.read().find((row: VoiceMessage) => row.envelope.clientId === draft.namespace);
    if (!prior) await store.archive(draft);
    const note: VoiceEnvelope = prior ? prior.envelope : {
      clientId: draft.namespace, conversation: this.scope, path: store.path(draft),
      waveform: draft.peaks.slice(), durationMs: draft.elapsed, digest: draft.attachment.digest
    };
    try {
      await new VoiceOutbox(history, history).send(note);
      await store.releaseDraft(draft);
      if (this.active) this.onBack();
    } catch (error) {
      if (this.active) await this.restore();
      throw error as Error;
    }
  }

  private async finish(): Promise<void> {
    const store = this.store;
    if (!store) return;
    await signalVoiceRecorder.savePreview((fd: number, values: number[], elapsed: number) =>
      store.save(fd, values, elapsed));
    if (this.active) await this.restore();
  }

  private async discard(): Promise<void> {
    if (this.recording) await signalVoiceRecorder.cancel();
    if (this.draft && this.store) {
      await this.player.close();
      await this.store.discard(this.draft);
    }
    this.reset();
  }

  build() {
    Column({ space: 18 }) {
      Row({ space: 14 }) {
        Button('Back').enabled(!this.busy).onClick(() => this.onBack())
        Text(this.conversation).fontSize(19).fontWeight(FontWeight.Medium).layoutWeight(1)
      }.width('100%').justifyContent(FlexAlign.Start)
      Blank()
      Text(this.preview ? (this.retry ? 'Unsent voice note' : this.replayId ? 'Sent voice note' : 'Saved voice draft') : this.recording ? (this.paused ? 'Paused' : 'Recording') : 'Voice note')
        .fontSize(23).fontWeight(FontWeight.Medium)
      Text((this.preview ? this.playhead / 1000 : this.elapsed / 1000).toFixed(1) +
        (this.preview ? ' / ' + ((this.duration || this.elapsed) / 1000).toFixed(1) : '') + ' s')
        .fontSize(18).id('sig07-waveform-status').fontColor('#545863')
      Row({ space: 2 }) {
        ForEach(this.peaks, (peak: number, index: number) => {
          Row().height(4 + peak * 0.8).width(4).borderRadius(2)
            .backgroundColor(!this.preview || index * this.duration <= this.playhead * this.peaks.length ?
              '#2754AD' : '#BBC7DF')
        }, (peak: number, index: number) => index + ':' + peak + ':' +
          (this.preview && index * this.duration <= this.playhead * this.peaks.length ? 'played' : 'waiting'))
      }.width('100%').height(92).justifyContent(FlexAlign.Center)
        .onAreaChange((oldArea, area) => { this.widthVp = Number(area.width); })
        .onClick((event: ClickEvent) => {
          if (!this.preview || this.busy || this.duration <= 0 || !this.peaks.length) return;
          const span = this.peaks.length * 6;
          const fraction = (event.x - (this.widthVp - span) / 2) / span;
          this.run(async () => { this.player.seek(Math.min(1, Math.max(0, fraction)) * this.duration); });
        })
      if (this.preview) {
        Slider({ value: this.playhead, min: 0, max: Math.max(1, this.duration) }).width('100%')
          .enabled(!this.busy && this.duration > 0)
          .onChange((value: number, mode: SliderChangeMode) => {
            if (mode === SliderChangeMode.End || mode === SliderChangeMode.Click) {
              this.run(async () => { this.player.seek(value); });
            }
          })
        Button(this.playing ? 'Pause playback' : 'Play voice note').enabled(!this.busy && this.duration > 0)
          .onClick(() => this.run(async () => this.playing ? this.player.pause() : this.player.play()))
        if (!this.replayId || this.retry) {
          Button(this.retry ? 'Retry' : 'Send voice note').enabled(!this.busy)
            .onClick(() => this.run(async () => this.send()))
        }
      } else if (this.recording) {
        Row({ space: 12 }) {
          Button(this.paused ? 'Resume' : 'Pause').enabled(!this.busy)
            .onClick(() => this.run(async () => signalVoiceRecorder.setPaused(!this.paused)))
          Button('Finish').enabled(!this.busy).onClick(() => this.run(async () => this.finish()))
        }
      } else {
        Button('Record voice note').id('sig07-waveform-play').enabled(!this.busy && !this.replayId && !!this.store)
          .onClick(() => this.run(async () =>
            signalVoiceRecorder.start(this.getUIContext().getHostContext() as common.UIAbilityContext)))
      }
      if ((this.preview && !this.retry && !this.replayId) || this.recording) {
        Button('Discard').fontColor('#9C242D').backgroundColor('#FDEDEF').enabled(!this.busy)
          .onClick(() => this.run(async () => this.discard()))
      }
      if (this.message) {
        Text(this.message).fontColor('#9C242D').textAlign(TextAlign.Center)
      }
      Blank()
      Text(VOICE_GATEWAY_ORIGIN ? 'Encrypted upload to the configured voice gateway.' : 'Local delivery only · A network connection is required to send.')
        .fontSize(14).fontColor('#545863').textAlign(TextAlign.Center)
    }.width('100%').height('100%').padding(20).alignItems(HorizontalAlign.Center).backgroundColor('#FBFCFF')
  }
}
