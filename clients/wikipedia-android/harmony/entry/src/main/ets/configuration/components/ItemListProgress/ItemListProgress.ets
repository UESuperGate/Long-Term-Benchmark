import { wikiTheme } from '../../WikiTheme'
import { WikiErrorView } from '../WikiErrorView/WikiErrorView'

@ComponentV2
export struct ItemListProgress {
  @Param loading: boolean = true
  @Param error: string | undefined = undefined
  @Param emptyMessage: ResourceStr | undefined = undefined
  @Event onRetry?: () => void

  build() {
    Column() {
      if (this.loading) {
        LoadingProgress().width(40).height(40).color(wikiTheme.progressive)
      } else if (this.error) {
        WikiErrorView({ caught: this.error, retryForGenericError: true, retryClickListener: this.onRetry })
      } else if (this.emptyMessage) {
        Text(this.emptyMessage).fontSize(16).fontColor(wikiTheme.secondary).textAlign(TextAlign.Center)
      }
    }.width('100%').padding({ left: 16, right: 16, top: 24, bottom: 24 })
  }
}
