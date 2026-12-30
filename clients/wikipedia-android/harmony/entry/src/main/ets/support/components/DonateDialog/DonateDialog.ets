import { common } from '@kit.AbilityKit'
import { wikiTheme } from '../../../configuration/WikiTheme'
import { tintFilter } from '../../../configuration/IconTint'
import { DonateDialogArgs } from '../../model/DonateDialog/DonateDialogArgs'
import { DonateDialogViewModel } from '../../viewmodel/DonateDialogViewModel'

@ComponentV2
export struct DonateDialog {
  @Param args: DonateDialogArgs = {}
  @Event onDismiss: () => void = () => {}
  @Event onGooglePay?: (amount: number | undefined, recurring: boolean) => void
  @Event onWebDonate?: (url: string) => void
  @Event onCampaignInvalidated?: (campaignId: string) => void
  @Event onAction?: (action: string, activeInterface: string, campaignId: string) => void
  @Local private vm: DonateDialogViewModel = new DonateDialogViewModel()

  aboutToAppear(): void {
    this.vm.initialize(this.args)
    if (this.vm.status === 'external') {
      setTimeout(() => this.webDonate(false), 0)
    } else if (this.vm.status === 'error') {
      this.getUIContext().getPromptAction().showToast({ message: this.vm.paymentError })
    }
  }

  private donateUrl(monthly: boolean): string {
    const resources = this.getUIContext().getHostContext()!.resourceManager
    const url = this.args.donateUrl ?? resources.getStringSync($r('app.string.donate_url').id,
      this.vm.campaignId, this.args.languageCode ?? 'en', this.args.appVersion ?? '', this.args.appInstallId ?? '')
    return monthly ? url + (url.includes('?') ? '&' : '?') + 'frequency=monthly' : url
  }

  private webDonate(monthly: boolean): void {
    const action = this.vm.fromDonationReminder ? 'other_method_click' : 'webpay_click'
    this.onAction?.(action, this.vm.activeInterface(), this.vm.campaignId)
    const url = this.donateUrl(monthly)
    if (this.onWebDonate) {
      this.onWebDonate(url)
    } else {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext
      context.startAbility({ action: 'ohos.want.action.viewData', uri: url }).catch(() => {})
    }
    this.onCampaignInvalidated?.(this.vm.campaignId)
    this.onDismiss()
  }

  private googleDonate(withAmount: boolean): void {
    if (!this.onGooglePay) {
      this.webDonate(this.vm.fromDonationReminderWrapUp)
      return
    }
    const action = this.vm.fromDonationReminder ? (withAmount ? 'gpay_click' : 'other_gpay_click') : 'gpay_click'
    this.onAction?.(action, this.vm.activeInterface(), this.vm.campaignId)
    this.onGooglePay(withAmount && this.vm.fromDonationReminder ? this.vm.donateAmount : undefined,
      this.vm.fromDonationReminderWrapUp)
    if (!this.vm.fromDonationReminder) this.onCampaignInvalidated?.(this.vm.campaignId)
  }

  @Builder
  private header() {
    if (!this.vm.fromDonationReminder || this.vm.fromDonationReminderWrapUp) {
      Column() {
        Text(this.vm.fromDonationReminderWrapUp ?
          $r('app.string.donation_reminders_eoe_donate_dialog_title') :
          $r('app.string.donate_gpay_dialog_title'))
          .fontSize(20).fontWeight(FontWeight.Bold).fontColor(wikiTheme.primary)
          .width('100%').padding({ left: 16, right: 16 })
        if (!this.vm.fromDonationReminderWrapUp) {
          Text($r('app.string.donate_gpay_dialog_description'))
            .fontSize(16).fontColor(wikiTheme.primary).width('100%')
            .padding({ left: 16, right: 16 }).margin({ top: 4, bottom: 16 })
        } else {
          Blank().height(16)
        }
        Divider().color(wikiTheme.border).strokeWidth(0.5)
      }.width('100%').alignItems(HorizontalAlign.Start)
    }
  }

  @Builder
  private choices() {
    Column() {
      this.header()
      Row({ space: 24 }) {
        Image($r('app.media.ic_heart_24')).width(24).height(24)
          .supportSvg2(true).colorFilter(tintFilter(wikiTheme.progressive))
        Text(this.vm.fromDonationReminder ?
          $r('app.string.donation_reminders_gpay_text', this.vm.donateAmountText) :
          $r('app.string.donate_gpay_dialog_pay_button'))
          .fontSize(16).fontWeight(FontWeight.Medium).fontColor(wikiTheme.progressive)
      }.width('100%').padding({ left: 16, right: 16, top: 12, bottom: 12 })
        .onClick(() => this.googleDonate(true))
      Divider().color(wikiTheme.border).strokeWidth(0.5)
      if (this.vm.fromDonationReminder) {
        Row({ space: 24 }) {
          Image($r('app.media.ic_heart_24')).width(24).height(24)
            .supportSvg2(true).colorFilter(tintFilter(wikiTheme.secondary))
          Text($r('app.string.donation_reminders_gpay_different_amount_text'))
            .fontSize(16).fontWeight(FontWeight.Medium).fontColor(wikiTheme.primary)
        }.width('100%').padding({ left: 16, right: 16, top: 12, bottom: 12 })
          .onClick(() => this.googleDonate(false))
        Divider().color(wikiTheme.border).strokeWidth(0.5)
      }
      Row({ space: 24 }) {
        Image($r('app.media.ic_open_in_new_black_24px')).width(24).height(24)
          .supportSvg2(true).colorFilter(tintFilter(wikiTheme.secondary))
        Text($r('app.string.donate_gpay_dialog_other_button'))
          .fontSize(16).fontColor(wikiTheme.primary)
      }.width('100%').padding({ left: 16, right: 16, top: 12, bottom: 12 })
        .onClick(() => this.webDonate(this.vm.fromDonationReminderWrapUp))
    }.width('100%').alignItems(HorizontalAlign.Start)
  }

  build() {
    Column() {
      Row() {
        Blank().width(32).height(4).borderRadius(2).backgroundColor(wikiTheme.secondary)
      }.width('100%').height(20).justifyContent(FlexAlign.Center)
      if (this.vm.status === 'loading') {
        Row() {
          LoadingProgress().width(48).height(48).color(wikiTheme.progressive)
        }.width('100%').padding({ top: 12, bottom: 12 }).justifyContent(FlexAlign.Center)
      } else if (this.vm.status === 'ready') {
        Scroll() {
          Column() {
            Blank().height(12)
            this.choices()
            Blank().height(16)
          }.width('100%').alignItems(HorizontalAlign.Start)
        }.width('100%').align(Alignment.TopStart)
      }
    }.width('100%').backgroundColor(wikiTheme.paper)
  }
}
