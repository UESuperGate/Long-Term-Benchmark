// Signal v8.30.0 AudioWaveFormGenerator, timestamped signed 16-bit PCM stage.
// Platform decoders supply PCM buffers and presentation timestamps in microseconds.
export const WAVEFORM_BAR_COUNT: number = 100;

export interface AudioWaveformRecord {
  durationUs: number;
  bars: Uint8Array;
  senderProvided: boolean;
}

// AudioHash.fromSenderProvided, Signal Android v8.30.0. Invalid metadata
// must not suppress local generation; valid remote metadata needs no media URI.
export function senderAudioWaveform(contentType: string, bars: Uint8Array | null,
  durationSeconds?: number): AudioWaveformRecord | null {
  if (!contentType.toLowerCase().startsWith('audio/') || !bars || bars.length === 0 || bars.length > 100) return null;
  const seconds = durationSeconds !== undefined && durationSeconds > 0 ? Math.min(durationSeconds, 86400) : 0;
  return {durationUs: Math.floor(seconds * 1000000), bars: bars.slice(), senderProvided: true};
}

// Database.proto AudioWaveFormData, compatible with Android backup records.
export function encodeAudioWaveform(record: AudioWaveformRecord): Uint8Array {
  if (!Number.isSafeInteger(record.durationUs) || record.durationUs < 0) throw new Error('Invalid waveform duration');
  const bytes: number[] = [];
  const varint = (input: number): void => {
    let n = input;
    while (n >= 128) { bytes.push(n % 128 + 128); n = Math.floor(n / 128); }
    bytes.push(n);
  };
  if (record.durationUs !== 0) { bytes.push(8); varint(record.durationUs); }
  if (record.bars.length > 0) {
    bytes.push(18); varint(record.bars.length);
    for (let i = 0; i < record.bars.length; i++) bytes.push(record.bars[i]);
  }
  if (record.senderProvided) bytes.push(24, 1);
  return Uint8Array.from(bytes);
}

export function decodeAudioWaveform(bytes: Uint8Array): AudioWaveformRecord {
  let position = 0;
  const varint = (): number => {
    let value = 0;
    let factor = 1;
    for (let i = 0; i < 10; i++) {
      if (position >= bytes.length) throw new Error('Truncated waveform protobuf');
      const part = bytes[position++];
      value += (part % 128) * factor;
      if (!Number.isSafeInteger(value)) throw new Error('Waveform integer exceeds precision');
      if (part < 128) return value;
      factor *= 128;
    }
    throw new Error('Invalid waveform varint');
  };
  const record: AudioWaveformRecord = { durationUs: 0, bars: new Uint8Array(), senderProvided: false };
  while (position < bytes.length) {
    const tag = varint();
    const field = Math.floor(tag / 8);
    const wire = tag % 8;
    if (field === 0) throw new Error('Invalid waveform field');
    if (wire === 0) {
      const value = varint();
      if (field === 1) record.durationUs = value;
      else if (field === 3) record.senderProvided = value !== 0;
    } else if (wire === 2) {
      const length = varint();
      if (length > bytes.length - position) throw new Error('Truncated waveform bytes');
      if (field === 2) record.bars = bytes.slice(position, position + length);
      position += length;
    } else if (wire === 1 || wire === 5) {
      position += wire === 1 ? 8 : 4;
      if (position > bytes.length) throw new Error('Truncated waveform field');
    } else throw new Error('Unsupported waveform wire type');
  }
  return record;
}

// Matches AudioFileInfo.resample, including unsigned bytes and repeated buckets.
export function renderAudioWaveform(bars: Uint8Array): number[] {
  if (bars.length === 0) return [];
  const rendered: number[] = [];
  for (let i = 0; i < 46; i++) {
    const start = Math.floor(i * bars.length / 46);
    const end = Math.min(bars.length, Math.max(start + 1, Math.floor((i + 1) * bars.length / 46)));
    let sum = 0;
    for (let j = start; j < end; j++) sum += bars[j];
    rendered.push(sum / (end - start) / 255);
  }
  return rendered;
}

export function canReuseAudioWaveform(record: AudioWaveformRecord, hasLocalUri: boolean, expectedBars: number = WAVEFORM_BAR_COUNT): boolean {
  if (!Number.isSafeInteger(record.durationUs) || record.durationUs < 0) return false;
  if (expectedBars !== WAVEFORM_BAR_COUNT) return hasLocalUri && record.bars.length === expectedBars;
  if (!hasLocalUri) return record.senderProvided;
  return record.bars.length > 0 && (record.senderProvided || record.bars.length === expectedBars);
}

export function meanSquareToBar(meanSquare: number): number {
  if (!Number.isFinite(meanSquare) || meanSquare < 0) throw new Error('Invalid sample energy');
  if (meanSquare === 0) return 0;
  const level = Math.max(0, 10 * Math.log10(meanSquare) + 60) / 60;
  return Math.min(255, Math.max(0, Math.round(255 * level)));
}

export class AudioWaveformAccumulator {
  private sums: number[];
  private counts: number[];
  constructor(private durationUs: number, private sampleRate: number,
    private channels: number, private barCount: number = WAVEFORM_BAR_COUNT) {
    if (![durationUs, sampleRate, channels, barCount].every((n: number) =>
      Number.isSafeInteger(n) && n > 0) || barCount > 10000 || channels > 32) {
      throw new Error('Invalid PCM format or duration');
    }
    this.sums = new Array<number>(barCount).fill(0);
    this.counts = new Array<number>(barCount).fill(0);
  }

  accumulate(samples: Int16Array, presentationTimeUs: number): void {
    if (!Number.isSafeInteger(presentationTimeUs)) throw new Error('Invalid PCM timestamp');
    const frames = Math.floor(samples.length / this.channels);
    for (let frame = 0; frame < frames; frame++) {
      const time = presentationTimeUs + Math.floor(frame * 1000000 / this.sampleRate);
      const bar = Math.trunc(time * this.barCount / this.durationUs);
      if (bar >= this.barCount) return;
      if (bar < 0) continue;
      for (let channel = 0; channel < this.channels; channel++) {
        const sample = samples[frame * this.channels + channel];
        this.sums[bar] += sample * sample;
        this.counts[bar]++;
      }
    }
  }

  waveform(): Uint8Array {
    return Uint8Array.from(this.sums.map((sum: number, i: number) =>
      this.counts[i] === 0 ? 0 : meanSquareToBar(sum / this.counts[i] / (32768 * 32768))));
  }
}
