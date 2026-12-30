import { LinkPreviewData, LinkPreviewState } from '../model/LinkPreviewDialog/LinkPreviewData'

@ObservedV2
export class LinkPreviewDialogViewModel {
  @Trace state: LinkPreviewState = 'loading'
  @Trace data: LinkPreviewData = { title: '', pageUri: '', extractHtml: '' }
  @Trace menuOpen: boolean = false

  initialize(data: LinkPreviewData, state: LinkPreviewState): void {
    this.data = data
    this.state = state
  }

  primaryLabel(): ResourceStr {
    if (this.state === 'offline') return $r('app.string.button_add_to_reading_list')
    if (this.state === 'error' || this.state === 'missing' || this.state === 'userMissing') {
      return $r('app.string.view_link_preview_error_button_dismiss')
    }
    if (this.data.fromPlaces) return $r('app.string.link_preview_dialog_share_button')
    if (this.data.isDisambiguation) return $r('app.string.button_continue_to_disambiguation')
    if (this.data.isTalkPage) return $r('app.string.button_continue_to_talk_page')
    return $r('app.string.button_continue_to_article')
  }

  secondaryLabel(): ResourceStr {
    if (this.data.fromPlaces) {
      return this.data.isInReadingList ? $r('app.string.link_preview_dialog_saved_button') :
        $r('app.string.link_preview_dialog_save_button')
    }
    return $r('app.string.menu_long_press_open_in_new_tab')
  }

  hasSecondary(): boolean {
    return this.state !== 'offline' && this.state !== 'error' && this.state !== 'missing' &&
      this.state !== 'userMissing'
  }
}
