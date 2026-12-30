export type VideoQualityPreset = 'LOW' | 'STANDARD' | 'HIGH'

export interface VideoQualityEstimation {
  preset: VideoQualityPreset
  formattedSize: string
  canUpload: boolean
}

@ComponentV2
export struct VideoQualitySelectorDialog {
  @Param mode: 'attachment' | 'settings' = 'settings'
  @Param selectedPreset: VideoQualityPreset = 'STANDARD'
  @Param videoSizeEstimations: VideoQualityEstimation[] = []
  @Param maxUploadSizeLabel?: string = undefined
  @Event onSubmit?: (preset: VideoQualityPreset) => void
  @Event onDismiss?: () => void
  @Local localSelectedPreset: VideoQualityPreset = 'STANDARD'

  aboutToAppear(): void { this.localSelectedPreset = this.selectedPreset }

  private str(id: Resource): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(id.id) ?? ''
  }
  private subtitle(): string {
    if (this.mode === 'settings') {
      return this.str($r('app.string.dialog_default_video_quality_selector_subtitle'))
    }
    const base = this.str($r('app.string.dialog_video_quality_selector_subtitle_no_file_size'))
    if (!this.maxUploadSizeLabel) { return base }
    const extra = this.getUIContext().getHostContext()?.resourceManager.getStringSync(
      $r('app.string.dialog_video_quality_selector_subtitle_file_size').id, this.maxUploadSizeLabel) ?? ''
    return base + extra
  }
  private title(preset: VideoQualityPreset): string {
    if (this.mode === 'settings') {
      switch (preset) {
        case 'LOW': return this.str($r('app.string.screen_advanced_settings_optimise_video_upload_quality_low'))
        case 'HIGH': return this.str($r('app.string.screen_advanced_settings_optimise_video_upload_quality_high'))
        default: return this.str($r('app.string.screen_advanced_settings_optimise_video_upload_quality_standard'))
      }
    }
    switch (preset) {
      case 'LOW': return this.str($r('app.string.common_video_quality_low'))
      case 'HIGH': return this.str($r('app.string.common_video_quality_high'))
      default: return this.str($r('app.string.common_video_quality_standard'))
    }
  }
  private description(preset: VideoQualityPreset): string {
    switch (preset) {
      case 'LOW': return this.str($r('app.string.common_video_quality_low_description'))
      case 'HIGH': return this.str($r('app.string.common_video_quality_high_description'))
      default: return this.str($r('app.string.common_video_quality_standard_description'))
    }
  }
  private sizeFor(preset: VideoQualityPreset): string {
    return this.videoSizeEstimations.find((item: VideoQualityEstimation) => item.preset === preset)?.formattedSize ?? ''
  }
  private presetEnabled(preset: VideoQualityPreset): boolean {
    return this.mode === 'settings' ||
      (this.videoSizeEstimations.find((item: VideoQualityEstimation) => item.preset === preset)?.canUpload ?? false)
  }
  private choices(): VideoQualityPreset[] {
    return this.mode === 'settings' ? ['LOW', 'STANDARD', 'HIGH'] :
      this.videoSizeEstimations.map((item: VideoQualityEstimation) => item.preset)
  }
  @Builder
  private choice(preset: VideoQualityPreset) {
    Row({ space: 16 }) {
      Radio({ value: preset, group: 'videoQuality' }).checked(this.localSelectedPreset === preset)
        .hitTestBehavior(HitTestMode.None)
      Column({ space: 4 }) {
        Text(this.mode === 'attachment' ? this.title(preset) + ' (' + this.sizeFor(preset) + ')' :
          this.title(preset)).fontSize(16).fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.compound_text_primary'))
        Text(this.description(preset)).fontSize(14).fontColor($r('app.color.compound_text_secondary'))
      }.layoutWeight(1).alignItems(HorizontalAlign.Start)
    }.width('100%').padding({ left: 16, right: 16, top: 8, bottom: 8 })
      .opacity(this.presetEnabled(preset) ? 1 : 0.5)
      .onClick(() => { if (this.presetEnabled(preset)) { this.localSelectedPreset = preset } })
  }
  build() {
    Stack({ alignContent: Alignment.Center }) {
      Row().width('100%').height('100%').backgroundColor($r('app.color.mtrl_scrim_color'))
        .onClick(() => this.onDismiss?.())
      // HIT-TEST: blocks-input: dialog content blocks taps on the dimmed host.
      Column() {
        Text($r('app.string.dialog_video_quality_selector_title')).fontSize(22)
          .fontColor($r('app.color.compound_text_primary')).padding({ left: 24, right: 24, top: 24 })
        Text(this.subtitle()).fontSize(14).fontColor($r('app.color.compound_text_secondary'))
          .padding({ left: 24, right: 24, top: 12, bottom: 12 })
        ForEach(this.choices(), (preset: VideoQualityPreset) => { this.choice(preset) },
          (preset: VideoQualityPreset) => preset + ':' + this.localSelectedPreset)
        Row({ space: 8 }) {
          Blank().layoutWeight(1)
          Button($r('app.string.action_cancel')).backgroundColor(Color.Transparent)
            .fontColor($r('app.color.compound_text_action_primary'))
            .onClick(() => this.onDismiss?.())
          Button($r('app.string.action_ok')).backgroundColor(Color.Transparent)
            .fontColor($r('app.color.compound_text_action_primary'))
            .onClick(() => this.onSubmit?.(this.localSelectedPreset))
        }.width('100%').padding({ left: 16, right: 16, bottom: 16 })
      }.width('90%').backgroundColor($r('app.color.compound_bg_canvas_default')).borderRadius(28)
    }.width('100%').height('100%')
  }
}
