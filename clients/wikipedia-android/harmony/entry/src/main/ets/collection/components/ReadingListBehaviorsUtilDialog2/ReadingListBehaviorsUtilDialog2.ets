import { WikipediaAlertDialog } from '../../../configuration/components/WikipediaAlertDialog/WikipediaAlertDialog'

@ComponentV2
export struct ReadingListBehaviorsUtilDialog2 {
  @Event onAllowMobileData: () => void = () => {}
  @Event onDismiss: () => void = () => {}

  build() {
    WikipediaAlertDialog({
      title: $r('app.string.dialog_title_download_only_over_wifi'),
      message: $r('app.string.dialog_text_download_only_over_wifi'),
      confirmButtonText: $r('app.string.dialog_title_download_only_over_wifi_allow'),
      dismissButtonText: $r('app.string.reading_list_download_using_mobile_data_cancel_button_text'),
      onConfirmButtonClick: () => {
        this.onAllowMobileData()
        this.onDismiss()
      },
      onDismissButtonClick: () => this.onDismiss(),
      onDismissRequest: () => this.onDismiss()
    })
  }
}
