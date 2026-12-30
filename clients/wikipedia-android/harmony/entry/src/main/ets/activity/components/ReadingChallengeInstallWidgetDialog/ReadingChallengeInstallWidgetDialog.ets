import { wikiTheme } from '../../../configuration/WikiTheme'
import { InfoActionScreen } from '../../../configuration/components/InfoActionScreen/InfoActionScreen'
import { TwoButtonBottomBar } from '../../../configuration/components/TwoButtonBottomBar/TwoButtonBottomBar'
import { AppButton } from '../../../configuration/components/AppButton/AppButton'

@ComponentV2
export struct ReadingChallengeInstallWidgetDialog {
  @Param pinWidgetSupported: boolean = false
  @Event onDismiss: () => void = () => {}
  @Event onImpression: () => void = () => {}
  @Event onClose: () => void = () => {}
  @Event onAccept: () => void = () => {}
  @Event onAddWidget: () => void = () => {}

  aboutToAppear(): void {
    this.onImpression()
  }

  private close(): void {
    this.onClose()
    this.onDismiss()
  }

  private accept(): void {
    this.onAccept()
    this.onDismiss()
  }

  private addWidget(): void {
    this.onAddWidget()
    this.onDismiss()
  }

  @Builder
  private preview() {
    Image($r('app.media.reading_challenge_blur_background'))
      .width('100%').height('100%').objectFit(ImageFit.Cover)
      .hitTestBehavior(HitTestMode.None)
    Image($r('app.media.reading_challenge_widget_example'))
      .width(112).height(142).objectFit(ImageFit.Contain)
      .borderRadius(12)
      .shadow({ radius: 12, color: $r('app.color.reading_challenge_widget_shadow'), offsetX: 0, offsetY: 12 })
  }

  @Builder
  private bottomContent() {
      if (this.pinWidgetSupported) {
        TwoButtonBottomBar({
          primaryButtonText: $r('app.string.reading_challenge_install_prompt_add'),
          secondaryButtonText: $r('app.string.reading_challenge_install_prompt_got_it'),
          onPrimaryOnClick: () => this.addWidget(),
          onSecondaryOnClick: () => this.accept()
        })
      } else {
        AppButton({ action: () => this.accept(), buttonBackground: wikiTheme.progressive }) {
          Text($r('app.string.reading_challenge_install_prompt_got_it'))
            .fontSize(14).fontColor(wikiTheme.paper).width('100%').textAlign(TextAlign.Center)
        }
      }
  }

  build() {
    InfoActionScreen({ title: $r('app.string.reading_challenge_install_prompt_title'),
      message: $r('app.string.reading_challenge_install_prompt_message'),
      onCloseClick: () => this.close(), previewContent: () => { this.preview() },
      bottomContent: () => { this.bottomContent() } })
  }
}
