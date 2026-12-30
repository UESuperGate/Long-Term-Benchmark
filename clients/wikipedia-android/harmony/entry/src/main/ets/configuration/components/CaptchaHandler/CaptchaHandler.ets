import { wikiTheme } from '../../WikiTheme'
import { HtmlText } from '../HtmlText/HtmlText'

@ComponentV2
export struct CaptchaHandler {
  @Param wiki: string = ''
  @Param prevTitle: string = ''
  @Param submitButtonText: ResourceStr | undefined = undefined
  @Param isModal: boolean = true
  @Param source: ResourceStr = ''
  @Param token: string = ''
  @Param errorText: ResourceStr | undefined = undefined
  @Param loading: boolean = false
  @Event onTokenChange: (token: string) => void = () => {}
  @Event onSubmit?: () => void
  @Event onRefresh?: () => void
  @Event onRequestAccount?: (url: string) => void

  private requestAccountText(): string {
    return this.getUIContext().getHostContext()?.resourceManager
      .getStringSync($r('app.string.edit_section_captcha_request_an_account_message').id) ?? ''
  }

  build() {
    Column({ space: 12 }) {
      Text($r('app.string.edit_section_captcha_message')).fontSize(16).fontColor(wikiTheme.primary)
      if (this.loading) {
        LoadingProgress().width(48).height(48).alignSelf(ItemAlign.Center)
      } else {
        Image(this.source).height(80).width('100%').objectFit(ImageFit.Contain).onClick(this.onRefresh)
          .animation({ duration: 200, curve: Curve.EaseInOut })
          .accessibilityText($r('app.string.captcha_image')).accessibilityDescription($r('app.string.captcha_image'))
        Text($r('app.string.edit_section_captcha_reload')).fontSize(12).fontColor(wikiTheme.secondary)
          .onClick(this.onRefresh)
      }
      TextInput({ text: this.token, placeholder: $r('app.string.edit_section_captcha_hint') })
        .id('captcha-token').onChange(this.onTokenChange).showError(this.errorText)
        .onSubmit(() => this.onSubmit?.())
      if (this.submitButtonText) {
        Button(this.submitButtonText).enabled(this.token.length > 0).onClick(this.onSubmit)
      }
      if (this.isModal) {
        HtmlText({ text: this.requestAccountText(), color: wikiTheme.progressive,
          linkInteractionListener: (url: string) => this.onRequestAccount?.(url) })
      }
    }.width('100%').padding(16)
  }
}
