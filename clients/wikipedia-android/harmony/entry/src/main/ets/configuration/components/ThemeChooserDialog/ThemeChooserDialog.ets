import { wikiTheme } from '../../WikiTheme'
import { tintFilter } from '../../IconTint'
import { ThemeColorCircularButton } from '../ThemeColorCircularButton/ThemeColorCircularButton'
import { ThemeChooserDialogViewModel, ThemeChooserSettings, defaultThemeChooserSettings, copyThemeChooserSettings } from '../../viewmodel/ThemeChooserDialogViewModel'

@ComponentV2
export struct ThemeChooserDialog {
  @Param isEditing: boolean = false
  @Param invokeSource: string = ''
  @Param initialSettings: ThemeChooserSettings = defaultThemeChooserSettings()
  @Param webViewInvalidateVersion: number = 0
  @Event onSettingsChanged: (settings: ThemeChooserSettings) => void = () => {}
  @Event onToggleDimImages: () => void = () => {}
  @Event onToggleReadingFocusMode: () => void = () => {}
  @Event onEditingPrefsChanged: () => void = () => {}
  @Event onCancelThemeChooser: () => void = () => {}
  @Event onDismiss: () => void = () => {}
  @Local vm: ThemeChooserDialogViewModel = new ThemeChooserDialogViewModel()

  aboutToAppear(): void {
    this.vm.init(this.initialSettings, this.isEditing)
  }

  @Monitor('webViewInvalidateVersion')
  private fontUpdateFinished(): void {
    this.vm.loadingFont = false
  }

  private changed(editing: boolean = false): void {
    this.onSettingsChanged(this.vm.settings)
    if (editing) this.onEditingPrefsChanged()
  }

  private changeSize(value: number): void {
    if (value === this.vm.multiplier()) return
    this.vm.setMultiplier(value)
    this.changed(this.isEditing)
  }

  private theme(mode: number): void {
    if (!this.vm.themeEnabled(mode) || this.vm.settings.theme === mode) return
    this.vm.selectTheme(mode)
    wikiTheme.select(mode)
    this.changed()
  }

  private matching(value: boolean): void {
    this.vm.matchSystem(value)
    wikiTheme.followSystem = value
    if (!value) wikiTheme.mode = this.vm.settings.theme
    this.changed()
  }

  private percent(): ResourceStr {
    const text = this.getUIContext().getHostContext()!.resourceManager.getStringSync(
      $r('app.string.text_size_percent', this.vm.percent()).id, this.vm.percent())
    return this.vm.multiplier() === 0 ? $r('app.string.text_size_percent_default', text) :
      $r('app.string.text_size_percent', this.vm.percent())
  }

  private checked(kind: string): boolean {
    switch (kind) {
      case 'syntax': return this.vm.settings.syntaxHighlight
      case 'typing': return this.vm.settings.typingSuggestions
      case 'lines': return this.vm.settings.lineNumbers
      case 'monospace': return this.vm.settings.monospaceFont
      case 'focus': return this.vm.settings.focusMode
      case 'match': return this.vm.settings.matchSystemTheme
      default: return this.vm.settings.dimImages
    }
  }

  private toggle(kind: string, value: boolean): void {
    if (kind === 'match') {
      this.matching(value)
      return
    }
    const next = copyThemeChooserSettings(this.vm.settings)
    if (kind === 'syntax') next.syntaxHighlight = value
    else if (kind === 'typing') next.typingSuggestions = value
    else if (kind === 'lines') next.lineNumbers = value
    else if (kind === 'monospace') next.monospaceFont = value
    else if (kind === 'focus') next.focusMode = value
    else next.dimImages = value
    this.vm.settings = next
    this.changed(this.isEditing)
    if (kind === 'focus') this.onToggleReadingFocusMode()
    if (kind === 'dim') this.onToggleDimImages()
  }

  @Builder
  private setting(label: ResourceStr, kind: string) {
    Row() {
      Text(label).fontSize(16).fontColor(kind === 'dim' && !this.vm.dark() ? wikiTheme.inactive : wikiTheme.primary)
        .layoutWeight(1)
      Toggle({ type: ToggleType.Switch, isOn: this.checked(kind) }).enabled(kind !== 'dim' || this.vm.dark())
        .onChange((value: boolean) => this.toggle(kind, value))
    }.width('100%').padding({ top: 8, bottom: 8 }).alignItems(VerticalAlign.Center)
  }

  @Builder
  private themeButton(mode: number, bg: ResourceColor, fg: ResourceColor) {
    ThemeColorCircularButton({ buttonSize: 40, defaultBackgroundColor: bg, selectedBackgroundColor: bg,
      textColor: fg, isSelected: this.vm.settings.theme === mode, action: () => this.theme(mode) })
      .opacity(this.vm.themeEnabled(mode) ? 1 : 0.2).enabled(this.vm.themeEnabled(mode))
      .margin({ left: 5, right: 5 })
  }

  build() {
    Stack({ alignContent: Alignment.TopEnd }) {
      Scroll() {
        Column() {
          Row() { Blank().width(24).height(4).backgroundColor(wikiTheme.border).borderRadius(2) }
            .width('100%').height(12).justifyContent(FlexAlign.Center)
          Text(this.isEditing ? $r('app.string.theme_category_editing') : $r('app.string.theme_category_reading'))
            .fontSize(16).fontWeight(FontWeight.Bold).fontColor(wikiTheme.primary).height(48).width('100%')
          Text(this.percent()).fontSize(16).fontColor(wikiTheme.placeholder).width('100%').textAlign(TextAlign.Center)
          Row() {
            Text('T').fontSize(16).fontWeight(FontWeight.Bold).fontColor(wikiTheme.primary)
              .width(32).height(32).textAlign(TextAlign.Center)
              .accessibilityText($r('app.string.text_size_decrease'))
              .accessibilityDescription($r('app.string.text_size_decrease')).onClick(() => this.changeSize(this.vm.multiplier() - 1))
            Slider({ value: this.vm.multiplier(), min: -5, max: 8, step: 1 })
              .layoutWeight(1).onChange((value: number) => this.changeSize(value))
            Text('T').fontSize(24).fontWeight(FontWeight.Bold).fontColor(wikiTheme.primary)
              .width(32).height(32).textAlign(TextAlign.Center)
              .accessibilityText($r('app.string.text_size_increase'))
              .accessibilityDescription($r('app.string.text_size_increase')).onClick(() => this.changeSize(this.vm.multiplier() + 1))
          }.width('100%').margin({ top: 4 }).alignItems(VerticalAlign.Center)

          if (this.isEditing) {
            this.setting($r('app.string.editing_syntax_highlight_label'), 'syntax')
            this.setting($r('app.string.editing_typing_suggestions'), 'typing')
            this.setting($r('app.string.editing_line_numbers_label'), 'lines')
            this.setting($r('app.string.editing_monospace_font_label'), 'monospace')
          } else {
            Row({ space: 8 }) {
              Button($r('app.string.font_family_sans_serif'))
                .fontSize(14).fontWeight(FontWeight.Bold).fontColor(wikiTheme.primary)
                .backgroundColor(wikiTheme.paper).border({ width: 1,
                  color: this.vm.settings.fontFamily === '' || this.vm.settings.fontFamily === 'sans-serif' ?
                    wikiTheme.progressive : wikiTheme.border })
                .layoutWeight(1).onClick(() => {
                  this.vm.setFontFamily('sans-serif'); this.changed()
                })
              Button($r('app.string.font_family_serif'))
                .fontSize(14).fontWeight(FontWeight.Bold).fontColor(wikiTheme.primary)
                .backgroundColor(wikiTheme.paper).border({ width: 1,
                  color: this.vm.settings.fontFamily === 'serif' ? wikiTheme.progressive : wikiTheme.border })
                .layoutWeight(1).onClick(() => {
                  this.vm.setFontFamily('serif'); this.changed()
                })
            }.width('100%').padding({ left: 16, right: 16, top: 16, bottom: 16 }).alignItems(VerticalAlign.Center)
            Row() {
              Image($r('app.media.ic_icon_reading_focus_mode')).width(24).height(24).supportSvg2(true)
                .colorFilter(tintFilter(wikiTheme.primary)).margin({ top: 12 })
              Column() {
                this.setting($r('app.string.reading_focus_mode'), 'focus')
              }.layoutWeight(1).margin({ left: 12 })
            }.width('100%')
            Text($r('app.string.reading_focus_mode_detail')).fontSize(11).fontColor(wikiTheme.primary)
              .margin({ left: 36, top: -8 })
          }
          Divider().strokeWidth(0.5).color(wikiTheme.border).margin({ top: 16, bottom: 16 })
          Text($r('app.string.color_theme_select')).fontSize(16).fontWeight(FontWeight.Bold).fontColor(wikiTheme.primary)
            .width('100%')
          Row() {
            this.themeButton(0, $r('app.color.white'), $r('app.color.gray700'))
            this.themeButton(3, $r('app.color.beige300'), $r('app.color.gray700'))
            this.themeButton(1, $r('app.color.gray300'), $r('app.color.gray100'))
            this.themeButton(2, $r('app.color.black'), $r('app.color.gray100'))
          }.width('100%').justifyContent(FlexAlign.Center)
          this.setting($r('app.string.theme_chooser_dialog_match_system_theme_switch_label'), 'match')
          if (!this.isEditing) {
            this.setting($r('app.string.theme_chooser_dialog_image_dimming_switch_label'), 'dim')
          }
        }.width('100%').padding({ left: 16, right: 16, bottom: 16 }).alignItems(HorizontalAlign.Start)
      }.width('100%').height('100%').align(Alignment.TopStart)
      if (this.vm.loadingFont) {
        Progress({ value: 0, type: ProgressType.Ring }).width(32).height(32).margin(8)
      }
    }.width('100%').height('100%').backgroundColor(wikiTheme.paper)
  }
}
