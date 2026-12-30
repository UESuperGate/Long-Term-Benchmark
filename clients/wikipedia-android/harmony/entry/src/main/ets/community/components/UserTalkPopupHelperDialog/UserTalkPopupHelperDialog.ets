import { wikiTheme } from '../../../configuration/WikiTheme'
import { ThankDialogContent } from '../../../configuration/components/ThankDialogContent/ThankDialogContent'
import { WikiPageTitle } from '../../../configuration/components/ArticleCard/ArticleCardModels'

@ComponentV2
export struct UserTalkPopupHelperDialog {
  @Require @Param pageTitle: WikiPageTitle
  @Require @Param revisionId: number
  @Require @Param pageId: number
  @Param mode: string = 'thank'
  @Param showContributions: boolean = true
  @Param showProfile: boolean = true
  @Param showThank: boolean = false
  @Local showThankConfirmation: boolean = false
  @Event onSendThanks: (pageTitle: WikiPageTitle, revisionId: number, pageId: number) => void = () => {}
  @Event onProfile: () => void = () => {}
  @Event onTalk: () => void = () => {}
  @Event onContributions: () => void = () => {}
  @Event onCancel: () => void = () => {}
  @Event onDismiss: () => void = () => {}

  build() {
    Column() {
      if (this.mode === 'menu' && !this.showThankConfirmation) {
        if (this.showProfile) {
          Text($r('app.string.menu_option_view_user_profile')).fontSize(16).fontColor(wikiTheme.primary)
            .width('100%').padding(16).onClick(() => { this.onProfile(); this.onDismiss() })
        }
        Text($r('app.string.menu_option_view_user_talk')).fontSize(16).fontColor(wikiTheme.primary)
          .width('100%').padding(16).onClick(() => { this.onTalk(); this.onDismiss() })
        if (this.showContributions) {
          Text($r('app.string.menu_option_view_user_contributions')).fontSize(16).fontColor(wikiTheme.primary)
            .width('100%').padding(16).onClick(() => { this.onContributions(); this.onDismiss() })
        }
        if (this.showThank) {
          Text($r('app.string.thank_label')).fontSize(16).fontColor(wikiTheme.primary)
            .width('100%').padding(16).onClick(() => { this.showThankConfirmation = true })
        }
      } else {
        ThankDialogContent()
        Row({ space: 8 }) {
          Button($r('app.string.thank_dialog_negative_button_text'))
            .fontSize(14).fontColor(wikiTheme.progressive).backgroundColor(Color.Transparent)
            .onClick(() => { this.onCancel(); this.onDismiss() })
          Button($r('app.string.thank_dialog_positive_button_text'))
            .fontSize(14).fontColor(wikiTheme.progressive).backgroundColor(Color.Transparent)
            .onClick(() => {
              this.onSendThanks(this.pageTitle, this.revisionId, this.pageId)
              this.onDismiss()
            })
        }.width('100%').justifyContent(FlexAlign.End).padding({ left: 24, right: 24, bottom: 16 })
      }
    }.width('100%').alignItems(HorizontalAlign.Start).backgroundColor(wikiTheme.paper)
      .borderRadius(28).constraintSize({ maxWidth: 560 })
  }
}
