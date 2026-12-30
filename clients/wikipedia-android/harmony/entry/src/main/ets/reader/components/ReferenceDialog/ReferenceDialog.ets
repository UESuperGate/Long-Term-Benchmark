import { wikiTheme } from '../../../configuration/WikiTheme'
import { tintFilter } from '../../../configuration/IconTint'
import { HtmlText } from '../../../configuration/components/HtmlText/HtmlText'
import { PageReference } from '../../model/ReferenceDialog/ReferenceModels'
import { ReferenceDialogViewModel } from '../../viewmodel/ReferenceDialogViewModel'

@ComponentV2
export struct ReferenceDialog {
  @Param references: PageReference[] = []
  @Param selectedIndex: number = 0
  @Param wikiSite: string = 'en'
  @Event onOpenLink: (url: string) => void = () => {}
  @Event onDismiss: () => void = () => {}
  @Local private vm: ReferenceDialogViewModel = new ReferenceDialogViewModel()
  private pager: SwiperController = new SwiperController()

  aboutToAppear(): void {
    this.vm.initialize(this.references, this.selectedIndex)
    if (this.references.length === 0) {
      this.onDismiss()
    }
  }

  private rtl(): boolean {
    const code = this.wikiSite.match(/^https?:\/\/([a-z-]+)\./)?.[1] ?? this.wikiSite
    return ['ar', 'fa', 'he', 'ur'].includes(code)
  }

  build() {
    Column() {
      Text($r('app.string.reference_title', '')).fontSize(16)
        .fontWeight(FontWeight.Medium).fontColor(wikiTheme.primary)
        .width('100%').height(48).padding({ left: 16, right: 8 })
      Row() { Divider().strokeWidth(0.5).color(wikiTheme.border) }
        .width('100%').padding({ left: 16, right: 16 })
      Swiper(this.pager) {
        ForEach(this.vm.references, (reference: PageReference) => {
          Scroll() {
            Row() {
              Text(this.vm.idText(reference)).fontSize(16).fontColor(wikiTheme.primary)
                .constraintSize({ minWidth: 24 })
              HtmlText({ text: this.vm.displayHtml(reference), style: { size: 16 },
                lineHeight: 22.4, color: wikiTheme.primary, copyOption: CopyOptions.LocalDevice,
                linkInteractionListener: (url: string) => this.onOpenLink(url) })
                .layoutWeight(1).margin({ left: 8 })
              if (this.vm.externalLinkOnly(reference)) {
                Image($r('app.media.ic_open_in_new_black_24px')).width(24).height(24)
                  .supportSvg2(true).colorFilter(tintFilter(wikiTheme.secondary))
                  .margin({ left: 16 }).hitTestBehavior(HitTestMode.None)
              }
            }.width('100%').padding(16).alignItems(VerticalAlign.Center)
          }.width('100%').height('100%').align(Alignment.TopStart)
        }, (reference: PageReference, index: number) => `${index}-${reference.id ?? ''}-${reference.text}-${reference.html}`)
      }.width('100%').layoutWeight(1).index(this.vm.selectedIndex).loop(false).indicator(false)
        .onChange((index: number) => this.vm.select(index))
      if (this.vm.references.length > 1) {
        Row() { Divider().strokeWidth(0.5).color(wikiTheme.border) }
          .width('100%').padding({ left: 16, right: 16 })
        Row() {
          ForEach(this.vm.references, (_reference: PageReference, index: number) => {
            Blank().width(8).height(8).borderRadius(4)
              .backgroundColor(index === this.vm.selectedIndex ? wikiTheme.progressive : wikiTheme.border)
              .margin({ left: 10, right: 10 })
              .onClick(() => this.pager.changeIndex(index, true))
          }, (_reference: PageReference, index: number) => `${index}-${this.vm.selectedIndex === index}`)
        }.width('100%').height(48).justifyContent(FlexAlign.Center).alignItems(VerticalAlign.Center)
      }
    }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
      .backgroundColor(wikiTheme.paper).direction(this.rtl() ? Direction.Rtl : Direction.Ltr)
  }
}
