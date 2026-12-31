import { webview } from '@kit.ArkWeb'
import { RecaptchaProofPageViewModel } from './viewmodel/RecaptchaProofPageViewModel'

@Builder
export function RecaptchaProofPageBuilder() {
  RecaptchaProofPage()
}

@ComponentV2
export struct RecaptchaProofPage {
  private controller: webview.WebviewController = new webview.WebviewController()
  @Local private model: RecaptchaProofPageViewModel = new RecaptchaProofPageViewModel()

  build() {
    NavDestination() {
      Column() {
        Web({ src: this.model.url, controller: this.controller })
          .javaScriptAccess(true)
          .width('100%')
          .layoutWeight(1)
          .margin({ top: 16 })
          .onOverrideUrlLoading((request: WebResourceRequest): boolean => {
            const url = request.getRequestUrl()
            if (url.startsWith('signalcaptcha://')) {
              this.model.receiveToken(url.substring('signalcaptcha://'.length))
              return true
            }
            return false
          })
      }
      .width('100%')
      .height('100%')
    }
    .title($r('app.string.RecaptchaProofActivity_complete_verification'))
    .backgroundColor($r('app.color.signal_colorBackground'))
  }
}
