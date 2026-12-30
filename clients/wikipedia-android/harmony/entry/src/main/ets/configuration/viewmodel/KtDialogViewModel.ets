@ObservedV2
export class KtDialogViewModel {
  @Trace primary: string = ''
  @Trace secondary: string = ''

  init(primary: string, secondary: string): void {
    this.primary = primary
    this.secondary = secondary
  }

  duplicate(otherTitles: string[]): boolean {
    return otherTitles.includes(this.primary.trim())
  }

  valid(otherTitles: string[], requireNonBlank: boolean, positiveEnabled: boolean): boolean {
    return positiveEnabled && (!requireNonBlank || !!this.primary.trim()) && !this.duplicate(otherTitles)
  }
}
