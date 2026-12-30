import { wikiTheme } from '../../WikiTheme'

@ComponentV2
export struct ListItemView {
  @Param title: string = ''
  @Param subtitle: string | undefined = undefined
  @Param image: ResourceStr | undefined = undefined
  @Event onSelectPage?: (background: boolean) => void
  @Event onSavePage?: () => void
  @Param isSaved: boolean = false
  @BuilderParam graph?: () => void

  @Builder
  menu() {
    Menu() {
      MenuItem({ content: $r('app.string.menu_long_press_open_page') }).onClick(() => this.onSelectPage?.(false))
      MenuItem({ content: $r('app.string.menu_long_press_open_in_new_tab') }).onClick(() => this.onSelectPage?.(true))
      MenuItem({ content: this.isSaved ? $r('app.string.link_preview_dialog_saved_button') :
        $r('app.string.article_menu_bar_save_button') }).onClick(this.onSavePage)
    }
  }

  build() {
    Row({ space: 16 }) {
      Column({ space: 3 }) {
        Text(this.title).fontSize(16).fontWeight(FontWeight.Bold).fontColor(wikiTheme.primary)
        if (this.subtitle) {
          Text(this.subtitle).fontSize(16).fontColor(wikiTheme.primary)
        }
        if (this.graph) {
          this.graph()
        }
      }.layoutWeight(1).alignItems(HorizontalAlign.Start)
      if (this.image) {
        Image(this.image).width(80).height(80).objectFit(ImageFit.Cover).borderRadius(8)
      }
    }.padding({ top: 16, bottom: 16 }).width('100%').alignItems(VerticalAlign.Top)
    .onClick(() => this.onSelectPage?.(false))
    .bindContextMenu(this.menu, ResponseType.LongPress)
  }
}
