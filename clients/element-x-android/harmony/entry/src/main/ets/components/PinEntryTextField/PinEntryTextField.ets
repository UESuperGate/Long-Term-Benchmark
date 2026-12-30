import { LengthMetrics } from '@kit.ArkUI'
import { PinEntry } from './PinEntryTextFieldModels'

@ComponentV2
export struct ElementPinEntryTextField {
  @Param pinEntry?: PinEntry = undefined
  @Param isSecured?: boolean = undefined
  @Event onValueChange?: (arg0: string) => void
  @Param initialIsFocus: boolean = false
  @Local focused: boolean = false
  @Local fieldHeight: number = 48

  aboutToAppear(): void {
    this.focused = this.initialIsFocus
  }

  private value(): string {
    return (this.pinEntry?.digits ?? []).join('').replace(/[^0-9]/g, '')
  }

  private label(): string {
    const manager = this.getUIContext().getHostContext()?.resourceManager
    const count = this.value().length
    const entered = manager?.getPluralStringValueSync($r('app.plural.a11y_digits_entered').id, count)
    return (manager?.getStringSync($r('app.string.a11y_pin_field').id) ?? '') + ', ' +
      (entered ?? '').replace('%1$d', count.toString())
  }

  build() {
    Stack() {
      Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Center,
        space: { main: LengthMetrics.vp(8), cross: LengthMetrics.vp(8) } }) {
        ForEach(this.pinEntry?.digits ?? [], (digit: Object, index: number) => {
          Text(index < this.value().length ? (this.isSecured ? '•' : this.value().charAt(index)) : '')
            .fontSize(22).fontWeight(FontWeight.Bold).fontColor($r('app.color.compound_text_primary'))
            .textAlign(TextAlign.Center).width(48).height(48)
            .backgroundColor(index < this.value().length ? $r('app.color.pin_digit_bg') : Color.Transparent)
            .border({ radius: 8, width: index < this.value().length ? 0 : this.focused && index === this.value().length ? 2 : 1,
              color: this.focused && index === this.value().length ?
                $r('app.color.compound_border_focused') : $r('app.color.compound_icon_primary') })
            .accessibilityLevel('no')
        }, (digit: Object, index: number) => index.toString() + ':' + this.value().length + ':' +
          this.focused + ':' + this.isSecured + ':' + (this.isSecured ? '' : this.value().charAt(index)))
      }.width('100%').onAreaChange((_old: Area, area: Area) => { this.fieldHeight = Number(area.height) })
      TextInput({ text: this.value() })
        .type(InputType.NUMBER_PASSWORD).showPasswordIcon(false).maxLength(this.pinEntry?.digits.length ?? 4)
        .width('100%').height(this.fieldHeight).opacity(0)
        .defaultFocus(true).accessibilityText(this.label())
        .onFocus(() => { this.focused = true }).onBlur(() => { this.focused = false })
        .onChange((text: string) => this.onValueChange?.(text))
    }.width('100%')
  }
}
