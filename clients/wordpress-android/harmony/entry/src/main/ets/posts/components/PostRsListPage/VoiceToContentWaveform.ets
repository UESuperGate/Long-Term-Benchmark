import { RecordingUpdate } from '../../../support/model/VoiceToContentDialog/VoiceToContentTypes';

/** Simplified ScrollingWaveformVisualizer placeholder (VoiceToContentScreen.kt). */
@ComponentV2
export struct VoiceToContentWaveform {
  @Param recordingUpdate: RecordingUpdate = new RecordingUpdate();
  private readonly barIndices: number[] =
    [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23];

  build() {
    Row({ space: 4 }) {
      ForEach(this.barIndices, (index: number) => {
        Column()
          .width(6)
          .height(this.barHeight(index))
          .borderRadius(3)
          .backgroundColor($r('app.color.design_default_color_primary'))
      }, (index: number) => `${index}-${this.recordingUpdate.amplitude}`)
    }
    .width('100%')
    .height(100)
    .justifyContent(FlexAlign.Center)
    .alignItems(VerticalAlign.Center)
  }

  private barHeight(index: number): number {
    const wave = Math.sin((index + this.recordingUpdate.amplitude * 10) * 0.55);
  const base = 24 + Math.abs(wave) * 48 * (0.3 + this.recordingUpdate.amplitude);
    return base;
  }
}