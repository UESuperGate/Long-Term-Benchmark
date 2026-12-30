import { wikiTheme } from '../../WikiTheme'
import { tintFilter } from '../../IconTint'

@ComponentV2
export struct WikiErrorView {
  @Param caught: string | undefined = undefined
  @Param pageTitle: string | undefined = undefined
  @Param errorType: string = 'generic'
  @Param retryForGenericError: boolean = false
  @Event retryClickListener?: () => void
  @Event backClickListener?: () => void
  @Event nextClickListener?: () => void
  @Event loginClickListener?: () => void
  @Param iconColor: ResourceColor = wikiTheme.placeholder
  @Param errorTextColor: ResourceColor = wikiTheme.placeholder

  private retry(): boolean {
    return this.errorType === 'offline' || this.errorType === 'timeout' ||
      (this.errorType === 'generic' && this.retryForGenericError)
  }

  private message(): Resource {
    switch (this.errorType) {
      case 'offline': return $r('app.string.view_wiki_error_message_offline')
      case 'timeout': return $r('app.string.view_wiki_error_message_timeout')
      case 'user': return $r('app.string.error_user_page_does_not_exist', this.pageTitle, this.pageTitle, this.pageTitle)
      case 'missing': return $r('app.string.error_page_does_not_exist')
      default: return $r('app.string.error_message_generic')
    }
  }

  private label(): Resource {
    if (this.retry()) {
      return $r('app.string.offline_load_error_retry')
    }
    switch (this.errorType) {
      case 'empty': return $r('app.string.error_next')
      case 'user':
      case 'missing': return $r('app.string.page_error_back_to_main')
      case 'loggedOut': return $r('app.string.reading_lists_login_button')
      default: return $r('app.string.error_back')
    }
  }

  build() {
    Column() {
      Image(this.errorType === 'offline' ? $r('app.media.ic_portable_wifi_off_black_24px') :
        this.errorType === 'user' ? $r('app.media.ic_userpage_error_icon') : $r('app.media.ic_error_black_24dp'))
        .width(72).height(72).supportSvg2(true).colorFilter(tintFilter(this.iconColor)).margin({ bottom: 24 })
      Text(this.message()).fontSize(16).fontColor(this.errorTextColor).lineHeight(19.2).textAlign(TextAlign.Center)
      Button(this.label()).constraintSize({ minHeight: 48 }).backgroundColor(wikiTheme.background)
        .fontSize(16).fontColor(wikiTheme.placeholder).margin({ top: 16 }).onClick(this.retry() ? this.retryClickListener :
          this.errorType === 'empty' ? this.nextClickListener :
          this.errorType === 'loggedOut' ? this.loginClickListener : this.backClickListener)
      if (this.caught) {
        Text(this.caught).fontSize(12).fontColor(this.errorTextColor).margin({ top: 16 })
      }
    }.width('100%').padding({ top: 16, bottom: 16 })
  }
}
