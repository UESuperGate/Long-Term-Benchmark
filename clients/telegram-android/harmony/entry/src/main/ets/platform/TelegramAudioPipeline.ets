export class TelegramAudioPipeline {
  sampleRateHz: number = 48000;
  playbackSpeed: number = 1.0;
  active: boolean = false;

  start(sampleRateHz: number, speed: number): void {
    this.sampleRateHz = sampleRateHz;
    this.playbackSpeed = speed;
    this.active = true;
  }

  stop(): void {
    this.active = false;
  }
}
