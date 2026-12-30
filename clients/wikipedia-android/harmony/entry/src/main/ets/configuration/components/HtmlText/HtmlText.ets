import { wikiTheme } from '../../WikiTheme'

@ComponentV2
export struct HtmlText {
  @Param text: string = ''
  @Param contentWidth: Length = '100%'
  @Param linkStyle: ResourceColor = wikiTheme.progressive
  @Param highlightStyle: ResourceColor = wikiTheme.background
  @Param style: Font = { size: 14 }
  @Param color: ResourceColor = wikiTheme.primary
  @Param maxLines: number = 2147483647
  @Param overflow: TextOverflow = TextOverflow.Ellipsis
  @Param lineHeight: number = 22.4
  @Event linkInteractionListener?: (url: string) => void
  @Event onLongClickLink?: (url: string, offset: Position) => void
  @Param textAlign: TextAlign = TextAlign.Start
  @Param autoSize: number | undefined = undefined
  @Param copyOption: CopyOptions = CopyOptions.None
  @Param linkBold: boolean = false

  private parts(): string[] {
    return this.text.split(/(<a\s[^>]*>.*?<\/a>|<b>.*?<\/b>|<strong>.*?<\/strong>|<em>.*?<\/em>|<i>.*?<\/i>|<mark>.*?<\/mark>)/gi)
  }

  private url(part: string): string {
    const match = part.match(/href=["']([^"']*)["']/i)
    return match ? match[1] : ''
  }

  private plain(part: string): string {
    return part.replace(/<br\s*\/?>/gi, '\n').replace(/<[^>]*>/g, '').replace(/&amp;/g, '&')
      .replace(/&nbsp;/g, ' ').replace(/&lt;/g, '<').replace(/&gt;/g, '>').replace(/&quot;/g, '"')
  }

  build() {
    Text() {
      ForEach(this.parts(), (part: string) => {
        if (/^<a\s/i.test(part)) {
          Span(this.plain(part)).fontColor(this.linkStyle)
            .fontWeight(this.linkBold ? FontWeight.Bold : FontWeight.Normal)
            .onClick(() => this.linkInteractionListener?.(this.url(part)))
        } else if (/^<(b|strong)>/i.test(part)) {
          Span(this.plain(part)).fontWeight(FontWeight.Bold)
        } else if (/^<(i|em)>/i.test(part)) {
          Span(this.plain(part)).fontStyle(FontStyle.Italic)
        } else if (/^<mark>/i.test(part)) {
          Span(this.plain(part)).textBackgroundStyle({ color: this.highlightStyle })
        } else {
          Span(this.plain(part))
        }
      }, (part: string, index: number) => index.toString() + part)
    }.width(this.contentWidth).font(this.style).fontColor(this.color).maxLines(this.maxLines).textOverflow({ overflow: this.overflow })
    .lineHeight(this.lineHeight).textAlign(this.textAlign).minFontSize(this.autoSize)
    .copyOption(this.copyOption)
    .onTextSelectionChange((start: number, end: number) => {
      if (end > start && this.onLongClickLink) {
        let position = 0
        this.parts().forEach((part: string) => {
          const next = position + this.plain(part).length
          if (start >= position && start < next && this.url(part)) {
            this.onLongClickLink?.(this.url(part), { x: start, y: end })
          }
          position = next
        })
      }
    })
  }
}
