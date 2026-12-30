import { wikiTheme } from '../../../configuration/WikiTheme'
import { tintFilter } from '../../../configuration/IconTint'
import { HtmlText } from '../../../configuration/components/HtmlText/HtmlText'
import { WikiErrorView } from '../../../configuration/components/WikiErrorView/WikiErrorView'
import { UserInformationData, UserInformationState } from '../../model/UserInformationDialog/UserInformationData'
import { UserInformationDialogViewModel } from '../../viewmodel/UserInformationDialogViewModel'

// Mount with openCustomDialog; the host supplies the Material 3 backboard.
@ComponentV2
export struct UserInformationDialog {
  @Require @Param info: UserInformationData
  @Param state: UserInformationState = 'loading'
  @Param errorType: string = 'generic'
  @Param errorMessage: string | undefined = undefined
  @Event onDismiss: () => void = () => {}
  @Event onImpression: () => void = () => {}
  @Local private vm: UserInformationDialogViewModel = new UserInformationDialogViewModel()
  private impressionSent: boolean = false

  aboutToAppear(): void {
    this.vm.initialize(this.info)
    this.sendImpression()
  }

  @Monitor('info')
  private onInfoChanged(): void {
    this.vm.initialize(this.info)
  }

  @Monitor('state')
  private onStateChanged(): void {
    this.sendImpression()
  }

  private sendImpression(): void {
    if (this.state === 'success' && !this.impressionSent) {
      this.impressionSent = true
      this.onImpression()
    }
  }

  build() {
    Column() {
      Text($r('app.string.patroller_tasks_edits_list_user_information_dialog_title'))
        .fontSize(24).fontWeight(FontWeight.Medium).fontColor(wikiTheme.primary)
        .width('100%').padding({ left: 24, right: 24, top: 24 })
      Scroll() {
        Column() {
          if (this.state === 'loading') {
            LoadingProgress().width(48).height(48).color(wikiTheme.progressive)
              .margin({ top: 16 })
          } else if (this.state === 'success') {
            Column() {
              Row({ space: 8 }) {
                Image($r('app.media.ic_timer_black_24dp')).supportSvg2(true)
                  .colorFilter(tintFilter(wikiTheme.progressive)).width(24).height(24)
                Column() {
                  HtmlText({ text: this.vm.joinedText(this.getUIContext()),
                    style: { size: 16 }, lineHeight: 24, color: wikiTheme.primary })
                }.layoutWeight(1).alignItems(HorizontalAlign.Start)
              }.width('100%').padding({ top: 12, bottom: 12 })
              Row({ space: 8 }) {
                Image($r('app.media.ic_mode_edit_white_24dp')).supportSvg2(true)
                  .colorFilter(tintFilter(wikiTheme.progressive)).width(24).height(24)
                Column() {
                  HtmlText({ text: this.vm.editCountText(this.getUIContext()),
                    style: { size: 16 }, lineHeight: 24, color: wikiTheme.primary })
                }.layoutWeight(1).alignItems(HorizontalAlign.Start)
              }.width('100%').padding({ top: 12, bottom: 12 })
            }.width('100%').padding({ left: 24, right: 24, top: 12 })
              .alignItems(HorizontalAlign.Start)
          } else {
            WikiErrorView({ errorType: this.errorType, caught: this.errorMessage,
              retryForGenericError: true,
              backClickListener: () => this.onDismiss(),
              retryClickListener: () => this.onDismiss() })
          }
        }.width('100%').alignItems(HorizontalAlign.Center)
      }.width('100%').align(Alignment.TopStart)
      Row() {
        Button($r('app.string.patroller_tasks_edits_list_user_information_dialog_close'))
          .buttonStyle(ButtonStyleMode.TEXTUAL).fontSize(14).fontColor(wikiTheme.progressive)
          .onClick(() => this.onDismiss())
      }.width('100%').justifyContent(FlexAlign.End)
        .padding({ left: 24, right: 24, top: 16, bottom: 16 })
    }.width('100%').alignItems(HorizontalAlign.Start)
  }
}
