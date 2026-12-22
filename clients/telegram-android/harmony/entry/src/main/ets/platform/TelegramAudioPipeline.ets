export class TelegramAudioPipeline {
  sampleRateHz: number = 48000;
  playbackSpeed: number = 1.0;
  active: boolean = false;
  softwareFallbackActive: boolean = false;

  start(sampleRateHz: number, speed: number): void {
    this.sampleRateHz = sampleRateHz;
    this.playbackSpeed = speed;
    this.active = true;
  }

  stop(): void {
    this.active = false;
  }

  synthesizeSoftwarePcmFrame(sampleCount: number = 480): Int16Array {
    this.softwareFallbackActive = true;
    const pcm = new Int16Array(sampleCount);
    for (let i = 0; i < sampleCount; i++) {
      pcm[i] = Math.round(8000 * Math.sin((2 * Math.PI * 440 * i) / this.sampleRateHz));
    }
    return pcm;
  }
}
