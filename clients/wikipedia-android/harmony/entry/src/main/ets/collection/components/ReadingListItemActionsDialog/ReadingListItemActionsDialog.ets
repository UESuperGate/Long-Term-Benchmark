import { wikiTheme } from '../../../configuration/WikiTheme'
import { tintFilter } from '../../../configuration/IconTint'
import { HtmlText } from '../../../configuration/components/HtmlText/HtmlText'
import { ReadingListItemActionsData, ReadingListItemAction } from '../../model/ReadingListItemActionsDialog/ReadingListItemActionsData'
import { ReadingListItemActionsDialogViewModel } from '../../viewmodel/ReadingListItemActionsDialogViewModel'

@ComponentV2
export struct ReadingListItemActionsDialog {
  @Require @Param data: ReadingListItemActionsData
  @Event onDismiss: () => void = () => {}
  @Event onAction: (action: ReadingListItemAction, pageId: number) => void = () => {}
  @Local private vm: ReadingListItemActionsDialogViewModel = new ReadingListItemActionsDialogViewModel()

  aboutToAppear(): void {
    this.vm.initialize(this.data)
  }

  private select(action: ReadingListItemAction): void {
    this.onDismiss()
    this.onAction(action, this.data.pageId)
  }

  build() {
    Column() {
      Row() {
        HtmlText({ text: this.data.displayTitle, style: { size: 16, weight: FontWeight.Medium },
          color: wikiTheme.primary, maxLines: 1, lineHeight: 20 })
      }.width('100%').height(54).padding({ left: 16, right: 16 })
      Divider().strokeWidth(0.5).color(wikiTheme.border).width('100%')
      Row() {
        Image($r('app.media.ic_offline_pin_black_24dp')).supportSvg2(true)
          .colorFilter(tintFilter(wikiTheme.placeholder)).width(24).height(24)
          .margin({ left: 16, right: 16 })
        Text($r('app.string.reading_list_article_offline')).fontSize(16)
          .fontColor(wikiTheme.primary).layoutWeight(1)
          .padding({ left: 16, right: 16 })
        Toggle({ type: ToggleType.Switch, isOn: this.data.offline })
          .hitTestBehavior(HitTestMode.None).margin({ right: 16 })
      }.width('100%').height(54).onClick(() => this.select('toggleOffline'))
      Row() {
        Image($r('app.media.ic_share')).supportSvg2(true)
          .colorFilter(tintFilter(wikiTheme.placeholder)).width(24).height(24)
          .margin({ left: 16, right: 16 })
        Text($r('app.string.reading_list_page_share')).fontSize(16)
          .fontColor(wikiTheme.primary).layoutWeight(1)
          .padding({ left: 16, right: 16 })
      }.width('100%').height(54).onClick(() => this.select('share'))
      Row() {
        Image($r('app.media.ic_icon_add_to_another_reading_list')).supportSvg2(true)
          .colorFilter(tintFilter(wikiTheme.placeholder)).width(24).height(24)
          .margin({ left: 16, right: 16 })
        Text(this.vm.collectionLabel(this.getUIContext())).fontSize(16)
          .fontColor(wikiTheme.primary).layoutWeight(1)
          .padding({ left: 16, right: 16 })
      }.width('100%').height(54).onClick(() => this.select('manageCollections'))
      if (!this.data.hasActionMode) {
        Row() {
          Image($r('app.media.ic_check_box_black_24dp')).supportSvg2(true)
            .colorFilter(tintFilter(wikiTheme.placeholder)).width(24).height(24)
            .margin({ left: 16, right: 16 })
          Text($r('app.string.reading_list_select_item')).fontSize(16)
            .fontColor(wikiTheme.primary).layoutWeight(1)
            .padding({ left: 16, right: 16 })
        }.width('100%').height(54).onClick(() => this.select('select'))
      }
      Divider().strokeWidth(0.5).color(wikiTheme.border)
        .width('100%').padding({ left: 72 })
      Row() {
        Image($r('app.media.ic_delete_white_24dp')).supportSvg2(true)
          .colorFilter(tintFilter(wikiTheme.placeholder)).width(24).height(24)
          .margin({ left: 16, right: 16 })
        Text(this.vm.removeLabel(this.getUIContext())).fontSize(16)
          .fontColor(wikiTheme.primary).layoutWeight(1)
          .padding({ left: 16, right: 16 })
      }.width('100%').height(54).onClick(() => this.select('delete'))
    }.width('100%').alignItems(HorizontalAlign.Start).backgroundColor(wikiTheme.paper)
  }
}
