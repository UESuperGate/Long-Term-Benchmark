import { abilityAccessCtrl, common } from '@kit.AbilityKit';
import media from '@ohos.multimedia.media';
import fs from '@ohos.file.fs';
import crypto from '@ohos.security.cryptoFramework';
import util from '@ohos.util';
import { OutgoingSessions } from './OutgoingSessions';
import { SignalAttachmentDraft } from './SignalAttachment';

// Matches the frozen Android AudioRecorder/MediaRecorderWrapper AAC profile.
// The private filename is removed before prepare/start can write any audio.
export class SignalVoiceRecorder {
  changed: (recording: boolean) => void = () => {};
  failed: (message: string) => void = () => {};
  private recorder: media.AVRecorder | null = null;
  private descriptor: number = -1;
  private generation: number = 0;
  private serial: Promise<void> = Promise.resolve();
  private failure: Error | null = null;

  meter: (peaks: number[], elapsed: number, paused: boolean) => void = () => {};
  private peaks: number[] = [];
  private paused: boolean = false;
  private timer: number = -1;
  private elapsed: number = 0;
  private since: number = 0;
  private meterEpoch: number = 0;
  private overview: number[] = [];
  private bucketSize: number = 1;
  private bucketCount: number = 0;

  private observe(peak: number): void {
    this.peaks.push(peak);
    if (this.peaks.length > 48) this.peaks.shift();
    if (this.bucketCount === 0) {
      if (this.overview.length === 48) {
        const compact: number[] = [];
        for (let i = 0; i < 48; i += 2) compact.push(Math.max(this.overview[i], this.overview[i + 1]));
        this.overview = compact;
        this.bucketSize *= 2;
      }
      this.overview.push(peak);
    } else {
      const last = this.overview.length - 1;
      this.overview[last] = Math.max(peak, this.overview[last]);
    }
    this.bucketCount = (this.bucketCount + 1) % this.bucketSize;
  }

  private duration(): number {
    return this.elapsed + (this.paused ? 0 : Math.max(0, Date.now() - this.since));
  }

  private stopMeter(): void {
    ++this.meterEpoch;
    if (this.timer >= 0) clearInterval(this.timer);
    this.timer = -1;
  }

  private startMeter(recorder: media.AVRecorder, generation: number): void {
    this.stopMeter();
    this.since = Date.now();
    this.paused = false;
    this.meter(this.peaks.slice(), this.elapsed, false);
    const epoch = this.meterEpoch;
    let sampling = false;
    this.timer = setInterval(() => {
      if (sampling || this.recorder !== recorder || this.generation !== generation || this.paused) return;
      sampling = true;
      Promise.resolve().then(() => recorder.getAudioCapturerMaxAmplitude()).then((amplitude: number) => {
        if (this.recorder !== recorder || this.generation !== generation || this.paused || this.meterEpoch !== epoch) return;
        this.observe(Math.min(100, Math.round(100 * Math.sqrt(Math.max(0, amplitude) / 32768))));
        this.meter(this.peaks.slice(), this.duration(), false);
      }).catch(() => {
        if (this.recorder === recorder && this.generation === generation && !this.paused && this.meterEpoch === epoch) {
          this.meter(this.peaks.slice(), this.duration(), false);
        }
      }).finally(() => { sampling = false; });
    }, 120);
  }

  setPaused(value: boolean): Promise<void> {
    const generation = this.generation;
    return this.enqueue(async () => {
      this.requireGeneration(generation);
      const current = this.recorder;
      if (!current) throw new Error('No active recording');
      if (this.paused === value) return;
      if (value) {
        await current.pause();
        this.requireGeneration(generation);
        this.elapsed = this.duration();
        this.paused = true;
        this.stopMeter();
        this.meter(this.peaks.slice(), this.elapsed, true);
      } else {
        await current.resume();
        this.requireGeneration(generation);
        this.startMeter(current, generation);
      }
    });
  }

  savePreview(save: (fd: number, peaks: number[], elapsed: number) => Promise<void>): Promise<void> {
    const generation = this.generation;
    return this.enqueue(async () => {
      this.requireGeneration(generation);
      if (!this.recorder || this.descriptor < 0) throw new Error('No active recording');
      const elapsed = this.duration();
      try {
        this.stopMeter();
        await this.recorder.stop();
        this.requireGeneration(generation);
        if (fs.statSync(this.descriptor).size < 1) throw new Error('Empty recording');
        fs.lseek(this.descriptor, 0);
        await save(this.descriptor, this.overview.slice(), elapsed);
      } finally { await this.release(); }
    });
  }
  private enqueue<T>(operation: () => Promise<T>): Promise<T> {
    const result = this.serial.then(operation);
    this.serial = result.then(() => {}, () => {});
    return result;
  }

  private requireGeneration(generation: number): void {
    if (generation !== this.generation) throw new Error('Voice recording cancelled');
    if (this.failure) throw this.failure;
  }

  private async release(): Promise<void> {
    this.stopMeter();
    const recorder = this.recorder;
    this.recorder = null;
    try { if (recorder) await recorder.release(); }
    finally {
      if (this.descriptor >= 0) {
        const descriptor = this.descriptor;
        this.descriptor = -1;
        fs.closeSync(descriptor);
      }
      this.changed(false);
    }
  }

  start(context: common.UIAbilityContext): Promise<void> {
    const generation = ++this.generation;
    return this.enqueue(async () => {
      await this.release();
      this.failure = null;
      this.requireGeneration(generation);
      const permission = await abilityAccessCtrl.createAtManager().requestPermissionsFromUser(context,
        ['ohos.permission.MICROPHONE']);
      this.requireGeneration(generation);
      if (permission.authResults.length !== 1 || permission.authResults[0] !== 0) {
        throw new Error('Microphone permission is required to record a voice message');
      }
      try {
        const token = new util.Base64Helper().encodeToStringSync((await crypto.createRandom().generateRandom(12)).data)
          .replace(/\//g, '_').replace(/\+/g, '-');
        this.requireGeneration(generation);
        const path = context.cacheDir + '/signal-recording-' + token + '.aac';
        if (fs.accessSync(path)) throw new Error('The private recording filename is already in use');
        this.descriptor = fs.openSync(path, fs.OpenMode.READ_WRITE | fs.OpenMode.CREATE | fs.OpenMode.TRUNC).fd;
        try { fs.unlinkSync(path); }
        catch (error) { fs.closeSync(this.descriptor); this.descriptor = -1; throw error as Error; }
        const recorder = await media.createAVRecorder();
        this.recorder = recorder;
        this.requireGeneration(generation);
        recorder.on('error', (error: Error) => {
          if (this.recorder !== recorder || generation !== this.generation) return;
          this.failure = error;
          this.failed(error.message || 'Voice recording failed');
          this.cancel().catch(() => {});
        });
        const config: media.AVRecorderConfig = {
          audioSourceType: media.AudioSourceType.AUDIO_SOURCE_TYPE_MIC,
          profile: { audioBitrate: 32000, audioChannels: 1, audioCodec: media.CodecMimeType.AUDIO_AAC,
            audioSampleRate: 44100, fileFormat: media.ContainerFormatType.CFT_AAC },
          url: 'fd://' + String(this.descriptor)
        };
        await this.recorder.prepare(config);
        this.requireGeneration(generation);
        await this.recorder.start();
        this.requireGeneration(generation);
        this.elapsed = 0;
        this.peaks = [];
        this.overview = [];
        this.bucketSize = 1;
        this.bucketCount = 0;
        this.startMeter(recorder, generation);
        this.changed(true);
      } catch (error) { await this.release(); throw error as Error; }
    });
  }

  stopAndStage(sessions: OutgoingSessions): Promise<SignalAttachmentDraft> {
    const generation = this.generation;
    return this.enqueue(async () => {
      this.requireGeneration(generation);
      if (!this.recorder || this.descriptor < 0) throw new Error('No voice recording is active');
      try {
        this.stopMeter();
        await this.recorder.stop();
        this.requireGeneration(generation);
        if (fs.statSync(this.descriptor).size <= 0) throw new Error('The voice recording is empty');
        const draft = await sessions.stageAttachmentFromDescriptor(this.descriptor, 'voice-message.aac', 'audio/aac', 1);
        if (generation !== this.generation) {
          await sessions.discardPendingAttachment(draft.id);
          throw new Error('Voice recording cancelled');
        }
        return draft;
      } finally { await this.release(); }
    });
  }

  cancel(): Promise<void> {
    ++this.generation;
    return this.enqueue(async () => this.release());
  }

  static synthesizeEmulatorPcmFrame(durationMs: number = 250): Uint8Array {
    const samples = Math.max(160, Math.floor((16000 * durationMs) / 1000));
    const buf = new Uint8Array(samples * 2);
    for (let i = 0; i < samples; i++) {
      const val = (i * 137) & 0x7fff;
      buf[i * 2] = val & 0xff;
      buf[i * 2 + 1] = (val >> 8) & 0xff;
    }
    return buf;
  }
}

export const signalVoiceRecorder = new SignalVoiceRecorder();
