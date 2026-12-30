// Implementation: HomePage
// libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/components/media/WaveformPlaybackView.kt
@ComponentV2
export struct ElementWaveformPlaybackView {
  @Param playbackProgress?: number = undefined
  @Param showCursor?: boolean = undefined
  @Param waveform?: number[] = undefined
  @Event onSeek?: (arg0: number) => void
  @Param isPlaying: boolean = false
  @Param durationMs: number = 0
  @Param playbackSpeed: number = 1
  @Param seekEnabled: boolean = true
  @Param brush?: Object = undefined
  @Param progressBrush?: Object = undefined
  @Param cursorBrush?: Object = undefined
  @Param lineWidth: number = 2
  @Param linePadding: number = 2

  build() {
    Stack({ alignContent: Alignment.Start }) {
      Row({ space: this.linePadding }) {
        ForEach(this.waveform ?? [], (sample: number, i: number) => {
          Row().width(this.lineWidth).height(Math.max(this.lineWidth, Math.min(1, sample) * 40)).borderRadius(this.lineWidth / 2)
            .backgroundColor(i < (this.playbackProgress ?? 0) * (this.waveform?.length ?? 0) ? $r('app.color.compound_icon_secondary') : $r('app.color.compound_icon_quaternary'))
        }, (sample: number, i: number) => i + ':' + sample + ':' + this.playbackProgress)
      }
      if (this.showCursor) {
        Row().width(2).height(40).backgroundColor($r('app.color.compound_icon_accent_tertiary')).offset({ x: (this.playbackProgress ?? 0) * 100 + '%' })
      }
    }.width('100%').height(40).clip(true).onClick((e: ClickEvent) => {
      if (this.seekEnabled) this.onSeek?.(Math.min(1, Math.max(0, e.x / Number(e.target.area.width))))
    })
  }
}
