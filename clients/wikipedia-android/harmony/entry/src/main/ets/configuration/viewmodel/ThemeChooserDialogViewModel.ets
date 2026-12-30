export interface ThemeChooserSettings {
  theme: number
  systemDark: boolean
  matchSystemTheme: boolean
  dimImages: boolean
  focusMode: boolean
  fontFamily: string
  textSizeMultiplier: number
  editingTextSizeMultiplier: number
  syntaxHighlight: boolean
  monospaceFont: boolean
  lineNumbers: boolean
  typingSuggestions: boolean
}

export function defaultThemeChooserSettings(): ThemeChooserSettings {
  // TODO(data-layer) Host replaces these values with the current preference snapshot.
  return {
    theme: 0, systemDark: false, matchSystemTheme: true, dimImages: true, focusMode: false,
    fontFamily: '', textSizeMultiplier: 0, editingTextSizeMultiplier: 0,
    syntaxHighlight: true, monospaceFont: false, lineNumbers: false, typingSuggestions: true
  }
}

export function copyThemeChooserSettings(source: ThemeChooserSettings): ThemeChooserSettings {
  return {
    theme: source.theme, systemDark: source.systemDark, matchSystemTheme: source.matchSystemTheme,
    dimImages: source.dimImages, focusMode: source.focusMode, fontFamily: source.fontFamily,
    textSizeMultiplier: source.textSizeMultiplier,
    editingTextSizeMultiplier: source.editingTextSizeMultiplier,
    syntaxHighlight: source.syntaxHighlight, monospaceFont: source.monospaceFont,
    lineNumbers: source.lineNumbers, typingSuggestions: source.typingSuggestions
  }
}

@ObservedV2
export class ThemeChooserDialogViewModel {
  @Trace settings: ThemeChooserSettings = defaultThemeChooserSettings()
  @Trace isEditing: boolean = false
  @Trace loadingFont: boolean = false
  private previousTheme: number = 0

  init(settings: ThemeChooserSettings, isEditing: boolean): void {
    this.settings = copyThemeChooserSettings(settings)
    this.isEditing = isEditing
    this.previousTheme = settings.theme
  }

  multiplier(): number {
    return this.isEditing ? this.settings.editingTextSizeMultiplier : this.settings.textSizeMultiplier
  }

  percent(): number {
    return Math.trunc(100 * (1 + this.multiplier() * 0.1))
  }

  setMultiplier(value: number): void {
    const clamped = Math.max(-5, Math.min(8, Math.round(value)))
    const next = copyThemeChooserSettings(this.settings)
    if (this.isEditing) next.editingTextSizeMultiplier = clamped
    else next.textSizeMultiplier = clamped
    this.settings = next
    this.loadingFont = !this.isEditing
  }

  dark(): boolean {
    return this.settings.theme === 1 || this.settings.theme === 2
  }

  themeEnabled(theme: number): boolean {
    return !this.settings.matchSystemTheme || (theme === 1 || theme === 2) === this.dark()
  }

  selectTheme(theme: number): void {
    if (theme === this.settings.theme || !this.themeEnabled(theme)) return
    const next = copyThemeChooserSettings(this.settings)
    next.theme = theme
    this.settings = next
  }

  matchSystem(enabled: boolean): void {
    if (enabled === this.settings.matchSystemTheme) return
    if (enabled) {
      this.previousTheme = this.settings.theme
      const dark = this.settings.systemDark
      const selected = this.dark()
      const next = copyThemeChooserSettings(this.settings)
      next.matchSystemTheme = true
      next.theme = dark === selected ? this.settings.theme : dark ?
        (this.previousTheme === 1 || this.previousTheme === 2 ? this.previousTheme : 1) :
        (this.previousTheme === 0 || this.previousTheme === 3 ? this.previousTheme : 0)
      this.settings = next
    } else {
      const next = copyThemeChooserSettings(this.settings)
      next.matchSystemTheme = false
      this.settings = next
    }
  }

  setFontFamily(fontFamily: string): void {
    const next = copyThemeChooserSettings(this.settings)
    next.fontFamily = fontFamily
    this.settings = next
  }
}
