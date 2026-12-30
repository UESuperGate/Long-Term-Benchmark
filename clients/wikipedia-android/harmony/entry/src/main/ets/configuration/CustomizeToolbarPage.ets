import { wikiTheme } from './WikiTheme'
import { CustomizeToolbarPageViewModel, ToolbarRow } from './viewmodel/CustomizeToolbarPageViewModel'

@Builder
export function CustomizeToolbarPageBuilder() {
  CustomizeToolbarPage()
}

@ComponentV2
export struct CustomizeToolbarPage {
  @Local vm: CustomizeToolbarPageViewModel = new CustomizeToolbarPageViewModel()
  private pathStack: NavPathStack = new NavPathStack()

  @Builder
  private row(row: ToolbarRow) {
    if (row.kind === 'description') {
      Text($r('app.string.customize_toolbar_shortcut_description_text'))
        .width('100%').padding(16).fontSize(16).lineHeight(18)
        .fontColor(wikiTheme.primary).backgroundColor(wikiTheme.paper)
    } else if (row.kind === 'headerToolbar' || row.kind === 'headerMenu') {
      Text(row.kind === 'headerToolbar' ? $r('app.string.customize_toolbar_category_toolbar') :
        $r('app.string.customize_toolbar_category_menu'))
        .height(48).padding({ left: 16 }).fontSize(16).fontWeight(FontWeight.Bold)
        .fontColor(wikiTheme.primary).width('100%').backgroundColor(wikiTheme.paper)
    } else if (row.kind === 'placeholder') {
      Row() {
        Text($r('app.string.customize_toolbar_drag_and_drop_placeholder'))
          .width('100%').padding(16).fontColor(wikiTheme.placeholder)
          .border({ width: 1, color: wikiTheme.placeholder, style: BorderStyle.Dotted })
      }.width('100%').padding({ left: 16, right: 16 })
    } else if (row.kind === 'reset') {
      Text($r('app.string.customize_toolbar_reset_to_default_button'))
        .width('100%').padding(16).fontSize(14).fontWeight(FontWeight.Medium)
        .fontColor(wikiTheme.progressive).backgroundColor(wikiTheme.paper)
        .onClick(() => this.vm.reset())
    } else if (row.action) {
      Row() {
        Row({ space: 16 }) {
          Image(row.action.icon).width(24).height(24).supportSvg2(true).fillColor(wikiTheme.primary)
          Text(row.action.title).fontColor(wikiTheme.primary).fontSize(16)
        }
        .layoutWeight(1).justifyContent(FlexAlign.Start)
        .padding({ left: 16, top: 13, bottom: 13 })
        .onClick(() => this.getUIContext().getPromptAction().showToast({
          message: $r('app.string.customize_toolbar_item_default_tooltip')
        }))
        Row() {
          Image($r('app.media.ic_draggable')).width(24).height(24)
            .supportSvg2(true).fillColor(wikiTheme.secondary)
        }.width(56).height(50).justifyContent(FlexAlign.Center)
          .onClick(() => this.getUIContext().getPromptAction().showToast({
            message: $r('app.string.customize_toolbar_item_drag_handle_default_tooltip')
          }))
      }
      .width('100%').backgroundColor(wikiTheme.paper)
    }
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          Image($r('app.media.ic_arrow_back_black_24dp'))
            .width(24).height(24).supportSvg2(true).fillColor(wikiTheme.primary)
            .margin({ left: 16, right: 32 })
            .onClick(() => this.pathStack.pop())
          Text($r('app.string.customize_toolbar_title'))
            .fontSize(20).fontWeight(FontWeight.Medium).fontColor(wikiTheme.primary)
        }
        .height(56).width('100%').justifyContent(FlexAlign.Start)
        .backgroundColor(wikiTheme.paper)
        List() {
          ForEach(this.vm.rows, (row: ToolbarRow) => {
            ListItem() {
              this.row(row)
            }
            .draggable(row.kind === 'item')
          }, (row: ToolbarRow) => row.key + ':' + row.kind)
        }
        .width('100%').layoutWeight(1)
      }
      .width('100%').height('100%').alignItems(HorizontalAlign.Start)
      .backgroundColor(wikiTheme.paper)
    }
    .hideTitleBar(true)
    .backgroundColor(wikiTheme.paper)
    .onReady((ctx: NavDestinationContext) => this.pathStack = ctx.pathStack)
  }
}
