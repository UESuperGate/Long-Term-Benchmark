import { wikiTheme } from '../../../configuration/WikiTheme'
import { tintFilter } from '../../../configuration/IconTint'
import { WikiPageTitle } from '../../../configuration/components/ArticleCard/ArticleCardModels'
import { WATCHLIST_EXPIRY_CHOICES, WatchlistExpiryChoice } from '../../model/WatchlistExpiryDialog/WatchlistExpiryChoice'
import { WatchlistExpiryDialogViewModel } from '../../viewmodel/WatchlistExpiryDialogViewModel'

@ComponentV2
export struct WatchlistExpiryDialog {
  @Require @Param pageTitle: WikiPageTitle
  @Event onWatch: (pageTitle: WikiPageTitle, expiry: string) => Promise<string> =
    async (_pageTitle: WikiPageTitle, expiry: string) => {
      // TODO(data-layer) Replace with the watch API and parsed server success message.
      return expiry
    }
  @Event onExpiryChanged: (expiry: string) => void = () => {}
  @Event onMessage: (message: string) => void = () => {}
  @Event onError: (error: string) => void = () => {}
  @Event onDismiss: () => void = () => {}
  @Local vm: WatchlistExpiryDialogViewModel = new WatchlistExpiryDialogViewModel()

  private async choose(choice: WatchlistExpiryChoice): Promise<void> {
    if (this.vm.busy) return
    this.vm.select(choice.expiry)
    try {
      const message = await this.onWatch(this.pageTitle, choice.expiry)
      this.vm.finish()
      this.onMessage(message)
      this.onExpiryChanged(choice.expiry)
      this.onDismiss()
    } catch (error) {
      this.vm.finish()
      this.onError(String(error))
      this.onDismiss()
    }
  }

  build() {
    Column() {
      Row() {
        Text($r('app.string.watchlist_expiry_dialog_title'))
          .fontSize(14).fontWeight(FontWeight.Medium).fontColor(wikiTheme.primary)
      }.width('100%').height(48).padding({ left: 16, right: 16 })
        .alignItems(VerticalAlign.Center).backgroundColor(wikiTheme.border)
      List() {
        // FOREACH-KEY: Expiry choice icon and title come from a constant list; selected state changes in the key.
        ForEach(WATCHLIST_EXPIRY_CHOICES, (choice: WatchlistExpiryChoice) => {
          ListItem() {
            Row() {
              if (choice.icon) {
                Image(choice.icon).width(24).height(24).supportSvg2(true)
                  .colorFilter(tintFilter($r('app.color.yellow500')))
              } else {
                Blank().width(24).height(24)
              }
              Text(choice.title).fontSize(16).fontColor(wikiTheme.primary)
                .fontWeight(this.vm.selected === choice.expiry ? FontWeight.Bold : FontWeight.Normal)
                .layoutWeight(1).padding({ left: 24, right: 24 })
              if (this.vm.selected === choice.expiry) {
                Image($r('app.media.ic_check_black_24dp')).width(24).height(24).supportSvg2(true)
                  .colorFilter(tintFilter(wikiTheme.primary))
              }
            }.width('100%').height(48).padding({ left: 16, right: 16 })
              .alignItems(VerticalAlign.Center).onClick(() => { this.choose(choice) })
          }
        }, (choice: WatchlistExpiryChoice) => choice.expiry + this.vm.selected)
      }.width('100%').height(240)
    }.width('100%').alignItems(HorizontalAlign.Start).backgroundColor(wikiTheme.paper)
  }
}
