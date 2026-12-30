import { tintFilter } from '../IconTint'
// Implementation: MessagesPage
// libraries/textcomposer/impl/src/main/kotlin/io/element/android/libraries/textcomposer/components/TextFormatting.kt
@ComponentV2
export struct ElementTextFormatting {
  @Param state?: Object = undefined

  @Event onFormat?: (index: number) => void
  private icons: Resource[] = [$r('app.media.ic_compound_bold'), $r('app.media.ic_compound_italic'), $r('app.media.ic_compound_underline'), $r('app.media.ic_compound_strikethrough'), $r('app.media.ic_compound_link'), $r('app.media.ic_compound_list_bulleted'), $r('app.media.ic_compound_list_numbered'), $r('app.media.ic_compound_indent_increase'), $r('app.media.ic_compound_indent_decrease'), $r('app.media.ic_compound_inline_code'), $r('app.media.ic_compound_code'), $r('app.media.ic_compound_quote')]
  private labels: Resource[] = [$r('app.string.rich_text_editor_format_bold'), $r('app.string.rich_text_editor_format_italic'), $r('app.string.rich_text_editor_format_underline'), $r('app.string.rich_text_editor_format_strikethrough'), $r('app.string.rich_text_editor_link'), $r('app.string.rich_text_editor_bullet_list'), $r('app.string.rich_text_editor_numbered_list'), $r('app.string.rich_text_editor_indent'), $r('app.string.rich_text_editor_unindent'), $r('app.string.rich_text_editor_inline_code'), $r('app.string.rich_text_editor_code_block'), $r('app.string.rich_text_editor_quote')]
  build() {
    Scroll() {
      Row({ space: 4 }) {
        ForEach(this.icons, (icon: Resource, index: number) => {
          Image(icon).width(36).height(36).padding(6).supportSvg2(true).colorFilter(tintFilter($r('app.color.compound_icon_primary')))
            .accessibilityText(this.labels[index]).accessibilityDescription(this.labels[index]).onClick(() => this.onFormat?.(index))
        }, (icon: Resource, index: number) => String(icon.id) + ':' + String(this.labels[index]))
      }
    }.width('100%').scrollable(ScrollDirection.Horizontal).align(Alignment.TopStart).scrollBar(BarState.Off)
  }
}
