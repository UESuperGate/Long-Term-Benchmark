import { common } from '@kit.AbilityKit';
import { jsonMap, WaveformPageOwner } from '../feature/WaveformPageOwner';
import { registerWaveformPageOwner } from '../integration/PageOwnerRegistry';

@Entry
@Component
struct Index {
  @State status: string = 'Ready';
  @StorageLink('waveformPreviewStatus') previewStatus: string = 'idle';
  @State bars: number[] = [];
  private owner?: WaveformPageOwner;

  async aboutToAppear(): Promise<void> {
    const context = getContext(this) as common.UIAbilityContext;
    this.owner = await WaveformPageOwner.create(context, jsonMap());
    registerWaveformPageOwner(this.owner);
  }

  private fullScale(): number[] {
    const samples: number[] = [];
    for (let index = 0; index < 100; index++) samples.push(32767);
    return samples;
  }

  private async generate(): Promise<void> {
    await this.owner?.generateWaveform(this.fullScale(), 2000000);
    this.status = JSON.stringify(this.owner?.currentState() ?? jsonMap());
  }

  private async prepareUpload(): Promise<void> {
    await this.owner?.startUploadGraph();
    await this.owner?.releaseHeldWaveform(this.fullScale(), 2000000);
    this.status = JSON.stringify(this.owner?.currentState() ?? jsonMap());
  }

  private async preview(): Promise<void> {
    this.previewStatus = 'loading';
    try {
      const samples = AppStorage.get<number[]>('waveformDecodedPcm') ?? this.fullScale();
      const duration = AppStorage.get<number>('waveformDecodedDurationUs') ?? 2000000;
      await this.owner?.requestRenderableWaveform(samples, duration);
      const state = this.owner?.currentState() ?? jsonMap();
      this.bars = Array.isArray(state['renderWaveform']) ? state['renderWaveform'] as number[] : [];
      this.status = JSON.stringify(state);
      this.previewStatus = 'ready';
    } catch (failure) {
      this.status = String(failure);
      this.previewStatus = 'error';
    }
  }

  build() {
    Column({ space: 16 }) {
      Text('Voice note waveforms').fontSize(26).fontWeight(FontWeight.Bold)
      Button('Open voice message waveform').id('waveform_preview_btn').onClick(() => { void this.preview(); })
      Row({ space: 2 }) {
        ForEach(this.bars, (bar: number, index: number) => {
          Column().width(3).height(Math.max(2, bar * 60)).backgroundColor('#3778bd')
        }, (_bar: number, index: number) => String(index))
      }
      Text(this.previewStatus)
      Button('Generate waveform').onClick(() => { void this.generate(); })
      Button('Prepare upload').onClick(() => { void this.prepareUpload(); })
      Text(this.status).fontSize(14)
    }
    .width('100%')
    .height('100%')
    .padding(24)
  }
}
