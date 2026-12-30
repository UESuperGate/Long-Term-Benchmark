import { wikiTheme } from '../../WikiTheme'
import { KtDialogViewModel } from '../../viewmodel/KtDialogViewModel'

@ComponentV2
export struct KtDialog {
  @Param primaryHint: ResourceStr = ''
  @Param secondaryHint: ResourceStr = ''
  @Param initialPrimary: string = ''
  @Param initialSecondary: string = ''
  @Param showSecondary: boolean = false
  @Param existingTitles: string[] = []
  @Param requireNonBlank: boolean = false
  @Param positiveEnabled: boolean = true
  @Param validationError: ResourceStr = ''
  @Event onTextChanged: (value: string) => void = () => {}
  @Event onConfirm: (primary: string, secondary: string) => void = () => {}
  @Event onCancel: () => void = () => {}
  @Event onDismiss: () => void = () => {}
  @Local vm: KtDialogViewModel = new KtDialogViewModel()

  aboutToAppear(): void {
    this.vm.init(this.initialPrimary, this.initialSecondary)
  }

  private error(): ResourceStr {
    return this.vm.duplicate(this.existingTitles) ?
      $r('app.string.reading_list_title_exists', this.vm.primary.trim()) : this.validationError
  }

  private confirm(): void {
    if (!this.vm.valid(this.existingTitles, this.requireNonBlank, this.positiveEnabled)) return
    this.onConfirm(this.vm.primary, this.vm.secondary)
    this.onDismiss()
  }

  build() {
    Column() {
      Column() {
        TextInput({ text: this.vm.primary, placeholder: this.primaryHint })
          .fontSize(16).fontColor(wikiTheme.primary).defaultFocus(true)
          .onChange((value: string) => {
            this.vm.primary = value
            this.onTextChanged(value)
          })
        if (this.error()) {
          Text(this.error()).fontSize(12).fontColor($r('app.color.red700')).width('100%')
        }
        if (this.showSecondary) {
          TextInput({ text: this.vm.secondary, placeholder: this.secondaryHint })
            .fontSize(16).fontColor(wikiTheme.primary)
            .onChange((value: string) => { this.vm.secondary = value })
        }
      }.width('100%').padding(16).alignItems(HorizontalAlign.Start)
      Row({ space: 8 }) {
        Button($r('app.string.text_input_dialog_cancel_button_text'))
          .fontSize(14).fontColor(wikiTheme.progressive).backgroundColor(Color.Transparent)
          .onClick(() => { this.onCancel(); this.onDismiss() })
        Button($r('app.string.text_input_dialog_ok_button_text'))
          .fontSize(14).fontColor(this.vm.valid(this.existingTitles, this.requireNonBlank, this.positiveEnabled) ?
            wikiTheme.progressive : wikiTheme.inactive).backgroundColor(Color.Transparent)
          .enabled(this.vm.valid(this.existingTitles, this.requireNonBlank, this.positiveEnabled))
          .onClick(() => this.confirm())
      }.width('100%').justifyContent(FlexAlign.End).padding({ left: 24, right: 24, bottom: 16 })
    }.width('100%').alignItems(HorizontalAlign.Start).backgroundColor(wikiTheme.paper)
      .borderRadius(28).constraintSize({ maxWidth: 560 })
  }
}
