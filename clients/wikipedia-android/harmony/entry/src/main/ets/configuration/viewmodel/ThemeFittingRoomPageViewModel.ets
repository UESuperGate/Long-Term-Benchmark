@ObservedV2
export class ThemeFittingRoomPageViewModel {
  // TODO(data-layer) Seed from Prefs and forward ChangeTextSizeEvent to article WebViews.
  @Trace textSizeMultiplier: number = 0
  @Trace fontFamily: string = 'sans-serif'

  @Computed
  get bodySize(): number {
    return 16 * (1 + this.textSizeMultiplier * 0.1)
  }

  // SETTER-UNUSED: ThemeChooserDialog supplies the values when the common sheet is wired in integration.
  updateTypography(multiplier: number, family: string): void {
    this.textSizeMultiplier = Math.max(-5, Math.min(8, multiplier))
    this.fontFamily = family === 'serif' ? 'serif' : 'sans-serif'
  }
}
